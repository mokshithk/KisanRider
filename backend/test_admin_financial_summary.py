from types import SimpleNamespace

import admin_router
import models


class _FakeGroupQuery:
    def __init__(self, rows):
        self._rows = rows

    def group_by(self, *args):
        return self

    def all(self):
        return self._rows


class _FakeDb:
    def __init__(self, rows):
        self._rows = rows

    def query(self, *args):
        return _FakeGroupQuery(self._rows)


class _SpyQuery:
    def __init__(self):
        self.filters = []

    def filter(self, expr):
        self.filters.append(expr)
        return self


def test_compute_settlement_financial_summary_aggregates_paid_and_pending():
    rows = [
        ("PENDING", 6, 19332.0, 386.64, 16907.86, 2037.5, 2037.5),
        ("PAID", 21, 488430.0, 9768.6, 469255.4, 10084.0, 10084.0),
    ]
    summary = admin_router._compute_settlement_financial_summary(_FakeDb(rows))

    assert summary["count"] == 27
    assert summary["gross_trade_value"] == 507762.0
    assert summary["platform_revenue"] == 10155.24
    assert summary["farmer_payouts"] == 486163.26
    assert summary["driver_payouts"] == 12121.5
    assert summary["total_payout_volume"] == 12121.5

    assert summary["paid"]["count"] == 21
    assert summary["paid"]["platform_revenue"] == 9768.6
    assert summary["pending"]["count"] == 6
    assert summary["pending"]["platform_revenue"] == 386.64


def test_compute_settlement_financial_summary_handles_empty_db():
    summary = admin_router._compute_settlement_financial_summary(_FakeDb([]))

    assert summary["count"] == 0
    assert summary["gross_trade_value"] == 0.0
    assert summary["platform_revenue"] == 0.0
    assert summary["farmer_payouts"] == 0.0
    assert summary["driver_payouts"] == 0.0
    assert summary["paid"]["count"] == 0
    assert summary["pending"]["count"] == 0


def test_apply_status_filter_supports_all_single_and_multi_statuses():
    # ALL / None should apply no filter
    q_none = admin_router._apply_status_filter(_SpyQuery(), models.Trip.status, None)
    assert q_none.filters == []
    q_all = admin_router._apply_status_filter(_SpyQuery(), models.Trip.status, "ALL")
    assert q_all.filters == []

    # Single status
    q_single = admin_router._apply_status_filter(_SpyQuery(), models.Trip.status, "pending")
    assert len(q_single.filters) == 1
    assert "status =" in str(q_single.filters[0]).lower()

    # Comma-separated multi-status
    q_multi = admin_router._apply_status_filter(
        _SpyQuery(), models.Trip.status, "DELIVERED, COMPLETED"
    )
    assert len(q_multi.filters) == 1
    assert "in" in str(q_multi.filters[0]).lower()
