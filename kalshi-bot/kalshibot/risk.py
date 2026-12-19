"""Fees, edge and position sizing. All money is in cents."""
from __future__ import annotations

import math
from dataclasses import dataclass, field


def taker_fee_cents(price_cents: int, count: int, rate: float = 0.07) -> int:
    """Kalshi's trading fee: round_up(rate * C * P * (1 - P)) dollars, P in dollars.

    0.07 is the general taker rate. It is largest at 50c (about 1.75c a contract)
    and tiny near 1c or 99c. Check the current fee schedule on kalshi.com: some
    series use a different rate, set it with fee_rate in config.toml.
    """
    if count <= 0:
        return 0
    p = price_cents / 100
    return math.ceil(round(rate * count * p * (1 - p) * 100, 6))


@dataclass
class Signal:
    """A trade a strategy wants: buy `side` of `ticker` because it thinks the
    chance of `side` winning is `prob`, while it costs `ask_cents`."""
    strategy: str
    ticker: str
    event_ticker: str
    side: str            # "yes" or "no"
    prob: float          # model probability that `side` pays out
    ask_cents: int       # price to buy one contract now
    ask_qty: int         # contracts available at that price
    min_edge_cents: float
    reason: str = ""
    meta: dict = field(default_factory=dict)

    def edge_cents(self, fee_rate: float = 0.07) -> float:
        """Expected profit per contract after fees, in cents."""
        fee_each = taker_fee_cents(self.ask_cents, 1, fee_rate)
        return self.prob * 100 - self.ask_cents - fee_each


@dataclass
class RiskLimits:
    bankroll_cents: int = 2500            # the most of your money the bot may use
    max_trade_cents: int = 250            # most it spends on one order
    max_market_cents: int = 500           # most it holds in one market
    max_event_cents: int = 600            # most it holds across one event (e.g. one city/day)
    max_exposure_cents: int = 2000        # most it has at risk at once
    daily_loss_limit_cents: int = 600     # stop buying for the day after losing this
    kelly_fraction: float = 0.15          # fraction of full Kelly to bet
    min_price_cents: int = 5              # skip long shots below this
    max_price_cents: int = 90             # skip near-certainties above this
    fee_rate: float = 0.07


def size_order(sig: Signal, limits: RiskLimits, *, cash_cents: int, exposure_cents: int,
               market_cents: int, event_cents: int) -> tuple[int, str]:
    """How many contracts to buy (0 = skip) and why."""
    price = sig.ask_cents
    if not (limits.min_price_cents <= price <= limits.max_price_cents):
        return 0, f"price {price}c outside {limits.min_price_cents}-{limits.max_price_cents}c"
    edge = sig.edge_cents(limits.fee_rate)
    if edge < sig.min_edge_cents:
        return 0, f"edge {edge:.1f}c < {sig.min_edge_cents}c"

    # Kelly for a binary contract bought at c that pays 1: f = (p - c) / (1 - c)
    c = (price + taker_fee_cents(price, 1, limits.fee_rate)) / 100
    kelly = max(0.0, (sig.prob - c) / (1 - c)) if c < 1 else 0.0
    bankroll = min(limits.bankroll_cents, cash_cents + exposure_cents)
    budget = min(
        kelly * limits.kelly_fraction * bankroll,
        limits.max_trade_cents,
        limits.max_market_cents - market_cents,
        limits.max_event_cents - event_cents,
        limits.max_exposure_cents - exposure_cents,
        cash_cents,
    )
    per_contract = price + taker_fee_cents(price, 1, limits.fee_rate)
    count = min(int(budget // per_contract), sig.ask_qty)
    # make sure the fee for the whole order (rounded once) still fits
    while count > 0 and count * price + taker_fee_cents(price, count, limits.fee_rate) > budget:
        count -= 1
    if count <= 0:
        return 0, f"budget {budget:.0f}c too small (kelly {kelly:.3f})"
    return count, f"edge {edge:.1f}c, kelly {kelly:.3f}, budget {budget:.0f}c"
