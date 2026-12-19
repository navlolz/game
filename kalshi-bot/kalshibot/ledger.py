"""SQLite record of every trade the bot makes (paper or live) and how it settled."""
from __future__ import annotations

import datetime as dt
import sqlite3


class Ledger:
    def __init__(self, path: str):
        self.db = sqlite3.connect(path)
        self.db.row_factory = sqlite3.Row
        self.db.execute("""
            CREATE TABLE IF NOT EXISTS trades (
                id INTEGER PRIMARY KEY,
                ts TEXT NOT NULL,
                mode TEXT NOT NULL,          -- paper / live
                strategy TEXT NOT NULL,
                ticker TEXT NOT NULL,
                event_ticker TEXT NOT NULL,
                side TEXT NOT NULL,
                count INTEGER NOT NULL,
                price_cents INTEGER NOT NULL,
                fee_cents INTEGER NOT NULL,
                prob REAL NOT NULL,
                reason TEXT,
                order_id TEXT,
                result TEXT,                 -- yes / no once settled
                pnl_cents INTEGER,
                settled_ts TEXT
            )""")
        self.db.commit()

    def record(self, mode, sig, count, price_cents, fee_cents, order_id=None):
        self.db.execute(
            "INSERT INTO trades (ts, mode, strategy, ticker, event_ticker, side, count, price_cents,"
            " fee_cents, prob, reason, order_id) VALUES (?,?,?,?,?,?,?,?,?,?,?,?)",
            (dt.datetime.now(dt.timezone.utc).isoformat(), mode, sig.strategy, sig.ticker,
             sig.event_ticker, sig.side, count, price_cents, fee_cents, sig.prob, sig.reason, order_id))
        self.db.commit()

    def open_trades(self, mode):
        return self.db.execute(
            "SELECT * FROM trades WHERE mode=? AND result IS NULL", (mode,)).fetchall()

    def settle(self, trade_id, result, pnl_cents):
        self.db.execute("UPDATE trades SET result=?, pnl_cents=?, settled_ts=? WHERE id=?",
                        (result, pnl_cents, dt.datetime.now(dt.timezone.utc).isoformat(), trade_id))
        self.db.commit()

    def exposure(self, mode):
        """(total, by market, by event) cost of open positions, in cents."""
        total, by_market, by_event = 0, {}, {}
        for t in self.open_trades(mode):
            cost = t["count"] * t["price_cents"] + t["fee_cents"]
            total += cost
            by_market[t["ticker"]] = by_market.get(t["ticker"], 0) + cost
            by_event[t["event_ticker"]] = by_event.get(t["event_ticker"], 0) + cost
        return total, by_market, by_event

    def realized_pnl(self, mode, since: dt.datetime | None = None) -> int:
        q, args = "SELECT COALESCE(SUM(pnl_cents),0) FROM trades WHERE mode=? AND result IS NOT NULL", [mode]
        if since:
            q += " AND settled_ts >= ?"
            args.append(since.astimezone(dt.timezone.utc).isoformat())
        return int(self.db.execute(q, args).fetchone()[0])

    def all_trades(self, mode):
        return self.db.execute("SELECT * FROM trades WHERE mode=? ORDER BY id", (mode,)).fetchall()
