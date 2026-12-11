import asyncio

import main


def test_unique_sorted_crops_deduplicates_and_sorts():
    rates = [
        {"district": "Kolar", "crop": "Tomato", "modal_price": "₹2200 / Qtl", "mandi": "Kolar APMC"},
        {"district": "Mysuru", "crop": "tomato", "modal_price": "₹2000 / Qtl", "mandi": "Mysuru APMC"},
        {"district": "Hassan", "crop": "Potato", "modal_price": "₹1800 / Qtl", "mandi": "Hassan APMC"},
        {"district": "Udupi", "crop": "  Arecanut  ", "modal_price": "₹40000 / Qtl", "mandi": "Udupi APMC"},
        {"district": "Mandya", "crop": "", "modal_price": "₹1000 / Qtl", "mandi": "Mandya APMC"},
    ]

    assert main._unique_sorted_crops(rates) == ["Arecanut", "Potato", "Tomato"]


def test_get_mandi_crops_uses_live_karnataka_feed_when_available(monkeypatch):
    captured = {}

    async def fake_fetch_live_rates(api_key, district):
        captured["district"] = district
        return [
            {"district": "Kolar", "crop": "Tomato", "modal_price": "₹2200 / Qtl", "mandi": "Kolar APMC"},
            {"district": "Ballari", "crop": "Onion", "modal_price": "₹2400 / Qtl", "mandi": "Ballari APMC"},
            {"district": "Mysuru", "crop": "Tomato", "modal_price": "₹2100 / Qtl", "mandi": "Mysuru APMC"},
        ]

    monkeypatch.setattr(main.data_gov_client, "get_data_gov_config", lambda: ("fake-key", ""))
    monkeypatch.setattr(main, "_fetch_live_rates", fake_fetch_live_rates)

    result = asyncio.run(main.get_mandi_crops())
    assert captured["district"] is None
    assert result["status"] == "success"
    assert result["source"] == "live"
    assert result["crops"] == ["Onion", "Tomato"]


def test_get_mandi_crops_falls_back_to_all_karnataka_mock_data(monkeypatch):
    async def fake_fetch_live_rates(api_key, district):
        return None

    monkeypatch.setattr(main.data_gov_client, "get_data_gov_config", lambda: ("fake-key", ""))
    monkeypatch.setattr(main, "_fetch_live_rates", fake_fetch_live_rates)

    result = asyncio.run(main.get_mandi_crops())
    assert result["status"] == "success"
    assert result["source"] == "mock"
    assert "Tomato" in result["crops"]
    assert "Arecanut" in result["crops"]
    # Strictly unique & sorted
    lowered = [c.lower() for c in result["crops"]]
    assert len(lowered) == len(set(lowered))
    assert result["crops"] == sorted(result["crops"], key=str.casefold)
