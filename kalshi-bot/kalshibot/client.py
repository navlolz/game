"""Minimal Kalshi Trade API v2 client.

Market data (markets, orderbooks) is public and needs no key, so paper trading
works without an account. Portfolio and order calls are signed with your API key:
the signature is RSA-PSS/SHA-256 over  timestamp_ms + METHOD + path  (path
includes /trade-api/v2, no query string).
"""
from __future__ import annotations

import base64
import logging
import time
import uuid
from urllib.parse import urlparse

import requests

log = logging.getLogger(__name__)

BASE_URLS = {
    "prod": "https://api.elections.kalshi.com/trade-api/v2",
    "demo": "https://demo-api.kalshi.co/trade-api/v2",
}


def dollars_to_cents(value) -> int | None:
    """'0.56' -> 56. Returns None for missing/empty values."""
    if value is None or value == "":
        return None
    return int(round(float(value) * 100))


def fp_to_int(value) -> int:
    """Fixed-point count string '10.00' -> 10 (whole contracts)."""
    if value is None or value == "":
        return 0
    return int(float(value))


def market_price(market: dict, field: str) -> int | None:
    """Read a price in cents from a market, e.g. field='yes_ask'.

    Uses the current '<field>_dollars' string and falls back to the old integer
    cents field if an older API version returns it.
    """
    cents = dollars_to_cents(market.get(f"{field}_dollars"))
    if cents is None and isinstance(market.get(field), (int, float)):
        cents = int(market[field])
    return cents


class KalshiClient:
    def __init__(self, environment: str = "prod", key_id: str | None = None,
                 private_key_path: str | None = None, timeout: float = 15.0):
        self.base_url = BASE_URLS[environment]
        self.base_path = urlparse(self.base_url).path
        self.key_id = key_id
        self.timeout = timeout
        self.session = requests.Session()
        self._private_key = None
        if key_id and private_key_path:
            from cryptography.hazmat.primitives import serialization
            with open(private_key_path, "rb") as f:
                self._private_key = serialization.load_pem_private_key(f.read(), password=None)

    @property
    def authenticated(self) -> bool:
        return self._private_key is not None

    # ---- low level -------------------------------------------------------
    def _sign(self, method: str, path: str) -> dict:
        from cryptography.hazmat.primitives import hashes
        from cryptography.hazmat.primitives.asymmetric import padding
        from cryptography.hazmat.primitives.asymmetric.ed25519 import Ed25519PrivateKey

        ts = str(int(time.time() * 1000))
        msg = (ts + method.upper() + self.base_path + path).encode()
        if isinstance(self._private_key, Ed25519PrivateKey):
            sig = self._private_key.sign(msg)
        else:
            sig = self._private_key.sign(
                msg,
                padding.PSS(mgf=padding.MGF1(hashes.SHA256()),
                            salt_length=padding.PSS.DIGEST_LENGTH),
                hashes.SHA256(),
            )
        return {
            "KALSHI-ACCESS-KEY": self.key_id,
            "KALSHI-ACCESS-SIGNATURE": base64.b64encode(sig).decode(),
            "KALSHI-ACCESS-TIMESTAMP": ts,
        }

    def _request(self, method: str, path: str, params=None, json=None, auth=False):
        headers = {"Accept": "application/json"}
        if auth:
            if not self.authenticated:
                raise RuntimeError("This call needs KALSHI_KEY_ID and KALSHI_PRIVATE_KEY_PATH")
            headers.update(self._sign(method, path))
        for attempt in range(4):
            resp = self.session.request(method, self.base_url + path, params=params,
                                        json=json, headers=headers, timeout=self.timeout)
            if resp.status_code == 429 or resp.status_code >= 500:
                wait = 2 ** attempt
                log.warning("Kalshi %s %s -> %s, retrying in %ss", method, path, resp.status_code, wait)
                time.sleep(wait)
                if auth:
                    headers.update(self._sign(method, path))
                continue
            if resp.status_code >= 400:
                raise RuntimeError(f"Kalshi {method} {path} failed {resp.status_code}: {resp.text[:500]}")
            return resp.json() if resp.content else {}
        resp.raise_for_status()

    # ---- market data (public) ---------------------------------------------
    def get_markets(self, **params) -> list[dict]:
        """All markets matching the filters, following the cursor."""
        params = {k: v for k, v in params.items() if v is not None}
        params.setdefault("limit", 200)
        out, cursor = [], None
        while True:
            if cursor:
                params["cursor"] = cursor
            data = self._request("GET", "/markets", params=params)
            out.extend(data.get("markets", []))
            cursor = data.get("cursor")
            if not cursor or not data.get("markets"):
                return out

    def get_market(self, ticker: str) -> dict:
        return self._request("GET", f"/markets/{ticker}").get("market", {})

    def get_orderbook(self, ticker: str) -> dict:
        """Returns {'yes': [(price_cents, qty), ...], 'no': [...]} of BIDS, best first."""
        data = self._request("GET", f"/markets/{ticker}/orderbook")
        book = data.get("orderbook_fp") or {}
        legacy = data.get("orderbook") or {}
        out = {}
        for side in ("yes", "no"):
            levels = book.get(f"{side}_dollars")
            if levels is not None:
                parsed = [(dollars_to_cents(p), fp_to_int(q)) for p, q in levels]
            else:  # older API shape: [[price_cents, qty], ...]
                parsed = [(int(p), int(q)) for p, q in (legacy.get(side) or [])]
            out[side] = sorted([lv for lv in parsed if lv[1] > 0], key=lambda lv: -lv[0])
        return out

    @staticmethod
    def best_ask(book: dict, side: str) -> tuple[int, int] | None:
        """Cheapest price to BUY `side`, and how many contracts are there.

        Kalshi's book only lists bids. Buying YES at p means matching a NO bid
        at 100 - p, so the YES ask is 100 minus the best NO bid (and vice versa).
        """
        other = "no" if side == "yes" else "yes"
        if not book.get(other):
            return None
        price, qty = book[other][0]
        return 100 - price, qty

    # ---- portfolio (signed) -------------------------------------------------
    def get_balance_cents(self) -> tuple[int, int]:
        """(cash balance, portfolio value) in cents."""
        d = self._request("GET", "/portfolio/balance", auth=True)
        cash = dollars_to_cents(d.get("balance_dollars"))
        if cash is None:
            cash = int(d.get("balance", 0))
        pv = dollars_to_cents(d.get("portfolio_value_dollars"))
        if pv is None:
            pv = int(d.get("portfolio_value", 0) or 0)
        return cash, pv

    def get_positions(self) -> list[dict]:
        out, cursor = [], None
        while True:
            params = {"limit": 100, "count_filter": "position"}
            if cursor:
                params["cursor"] = cursor
            d = self._request("GET", "/portfolio/positions", params=params, auth=True)
            out.extend(d.get("market_positions", []))
            cursor = d.get("cursor")
            if not cursor or not d.get("market_positions"):
                return out

    def buy(self, ticker: str, side: str, count: int, limit_cents: int) -> dict:
        """Buy `count` contracts of `side` at up to `limit_cents` each.

        Immediate-or-cancel: whatever can fill right now fills, the rest is
        cancelled, so the bot never leaves stale orders sitting on the book.
        Returns the order dict (see fill_count_fp, taker_fees_dollars).
        """
        body = {
            "ticker": ticker,
            "action": "buy",
            "side": side,
            "count": int(count),
            "time_in_force": "immediate_or_cancel",
            "client_order_id": str(uuid.uuid4()),
            f"{side}_price_dollars": f"{limit_cents / 100:.2f}",
        }
        return self._request("POST", "/portfolio/orders", json=body, auth=True).get("order", {})
