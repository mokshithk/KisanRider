import asyncio
import json

import httpx

import data_gov_client
import main
import payment_service


def test_build_data_gov_request_direct_vs_proxy(monkeypatch):
    monkeypatch.delenv("DATA_GOV_PROXY_URL", raising=False)
    url, params, headers = data_gov_client.build_data_gov_request(
        "k-123",
        district="Mandya",
        limit=100,
    )
    assert url == data_gov_client.DATA_GOV_BASE_URL
    assert params == {
        "api-key": "k-123",
        "format": "json",
        "limit": 100,
        "filters[state.keyword]": "Karnataka",
        "filters[district]": "Mandya",
    }
    assert headers == {"User-Agent": "KisanRiderApp/1.0"}

    monkeypatch.setenv("DATA_GOV_PROXY_URL", "https://example.vercel.app/api/mandi-rates")
    p_url, p_params, p_headers = data_gov_client.build_data_gov_request(
        "k-123",
        district="Mandya",
        limit=500,
    )
    assert p_url == "https://example.vercel.app/api/mandi-rates"
    assert p_params == {"limit": 500, "district": "Mandya"}
    assert p_headers == {
        "User-Agent": "KisanRiderApp/1.0",
        "x-data-gov-api-key": "k-123",
    }


def test_district_matches_handles_aliases():
    assert data_gov_client.district_matches("Mandya", "Mandya")
    assert data_gov_client.district_matches("Bengaluru South", "Bengaluru Urban")
    assert data_gov_client.district_matches("Bijapur", "Vijayapura")
    assert not data_gov_client.district_matches("Mandya", "Kolar")


def test_fetch_live_rates_uses_proxy_and_karnataka_fallback(monkeypatch):
    calls = []

    def handler(request: httpx.Request) -> httpx.Response:
        calls.append((str(request.url.copy_with(query=None)), dict(request.url.params), dict(request.headers)))
        if request.url.params.get("district"):
            return httpx.Response(200, json={"records": []})
        return httpx.Response(
            200,
            json={
                "records": [
                    {
                        "state": "Karnataka",
                        "district": "Bengaluru South",
                        "market": "Ramanagara APMC",
                        "commodity": "Tomato",
                        "modal_price": 2400,
                    },
                    {
                        "state": "Karnataka",
                        "district": "Mandya",
                        "market": "Mandya APMC",
                        "commodity": "Ragi",
                        "modal_price": 3200,
                    },
                ]
            },
        )

    transport = httpx.MockTransport(handler)
    real_async_client = httpx.AsyncClient
    monkeypatch.setattr(
        main.httpx,
        "AsyncClient",
        lambda *args, **kwargs: real_async_client(transport=transport, *args, **kwargs),
    )
    monkeypatch.setenv("DATA_GOV_PROXY_URL", "https://example.vercel.app/api/mandi-rates")

    rates = asyncio.run(main._fetch_live_rates("my-secret-key", "Bengaluru Urban"))
    assert rates == [
        {
            "district": "Bengaluru South",
            "crop": "Tomato",
            "modal_price": "₹2400 / Qtl",
            "mandi": "Ramanagara APMC",
        }
    ]
    assert len(calls) == 2
    assert calls[0][0] == "https://example.vercel.app/api/mandi-rates"
    assert calls[0][2]["x-data-gov-api-key"] == "my-secret-key"
    assert "district" not in calls[1][1]


def test_payment_service_resolves_crop_rate_via_proxy(monkeypatch):
    payment_service.clear_rate_cache()

    def handler(request: httpx.Request) -> httpx.Response:
        assert str(request.url.copy_with(query=None)) == "https://example.vercel.app/api/mandi-rates"
        return httpx.Response(
            200,
            text=json.dumps(
                {
                    "records": [
                        {
                            "state": "Karnataka",
                            "district": "Bengaluru South",
                            "market": "City APMC",
                            "commodity": "Tomato",
                            "modal_price": 2500,
                        }
                    ]
                }
            ),
        )

    transport = httpx.MockTransport(handler)
    real_client = httpx.Client
    monkeypatch.setattr(
        payment_service.httpx,
        "Client",
        lambda *args, **kwargs: real_client(transport=transport, *args, **kwargs),
    )
    monkeypatch.setenv("DATA_GOV_PROXY_URL", "https://example.vercel.app/api/mandi-rates")
    monkeypatch.setenv("DATA_GOV_API_KEY", "my-key")

    rate, source, mandi = payment_service.resolve_delivery_crop_rate_per_kg(
        "Tomatoes",
        district="Bengaluru Urban",
    )
    assert rate == 25.0
    assert source == "mandi_api"
    assert mandi == "City APMC"
