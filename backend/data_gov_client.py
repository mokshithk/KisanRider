"""
Shared upstream client configuration for Data.gov.in Agmarknet mandi rates.

Supports direct calls (on Indian servers / localhost) as well as routing through
`DATA_GOV_PROXY_URL` (e.g. a Vercel Mumbai `bom1` serverless relay) when the
backend host's outbound IP is blocked by Data.gov.in.
"""

from __future__ import annotations

import os
from typing import Dict, Optional, Tuple

DATA_GOV_BASE_URL = (
    "https://api.data.gov.in/resource/9ef84268-d588-465a-a308-a864a43d0070"
)

_DISTRICT_ALIASES: Dict[str, Tuple[str, ...]] = {
    "ballari": ("ballari", "bellary"),
    "belagavi": ("belagavi", "belgaum"),
    "bengaluru rural": ("bengaluru rural", "bangalore rural", "bengaluru north"),
    "bengaluru urban": (
        "bengaluru urban",
        "bengaluru",
        "bengaluru south",
        "bangalore",
    ),
    "chamarajanagar": ("chamarajanagar", "chamrajnagar"),
    "chikkamagaluru": ("chikkamagaluru", "chikmagalur"),
    "kalaburagi": ("kalaburagi", "gulbarga"),
    "mysuru": ("mysuru", "mysore"),
    "shivamogga": ("shivamogga", "shimoga"),
    "tumakuru": ("tumakuru", "tumkur"),
    "vijayapura": ("vijayapura", "bijapur", "vijayapura (bijapur)"),
}


def get_data_gov_config() -> Tuple[str, str]:
    """Return `(DATA_GOV_API_KEY, DATA_GOV_PROXY_URL)` stripped from env."""
    api_key = (os.environ.get("DATA_GOV_API_KEY") or "").strip()
    proxy_url = (os.environ.get("DATA_GOV_PROXY_URL") or "").strip()
    return api_key, proxy_url


def has_live_data_gov_config() -> bool:
    """Return True if either a direct API key or a proxy URL is configured."""
    api_key, proxy_url = get_data_gov_config()
    return bool(api_key or proxy_url)


def district_matches(
    record_district: str,
    filter_district: Optional[str],
) -> bool:
    """Case-insensitive match between an Agmarknet district and our district list."""
    if filter_district is None:
        return True
    rec = (record_district or "").strip().lower()
    target = filter_district.strip().lower()
    if not rec or not target:
        return False
    if rec == target:
        return True
    return rec in _DISTRICT_ALIASES.get(target, ())


def build_data_gov_request(
    api_key: str,
    *,
    district: Optional[str] = None,
    limit: int = 500,
    user_agent: str = "KisanRiderApp/1.0",
    proxy_url: Optional[str] = None,
) -> Tuple[str, dict, dict]:
    """
    Build `(url, params, headers)` for fetching Karnataka Agmarknet records.

    When `proxy_url` (or `DATA_GOV_PROXY_URL` env) is set, routes the request
    through the Mumbai relay with the key in `x-data-gov-api-key` rather than
    hitting `api.data.gov.in` directly.
    """
    resolved_proxy = (
        proxy_url
        if proxy_url is not None
        else (os.environ.get("DATA_GOV_PROXY_URL") or "")
    ).strip()

    clean_key = (api_key or "").strip()
    clean_district = (district or "").strip()

    if resolved_proxy:
        params: dict = {"limit": limit}
        if clean_district:
            params["district"] = clean_district
        headers = {"User-Agent": user_agent}
        if clean_key:
            headers["x-data-gov-api-key"] = clean_key
        return resolved_proxy, params, headers

    params = {
        "api-key": clean_key,
        "format": "json",
        "limit": limit,
        "filters[state.keyword]": "Karnataka",
    }
    if clean_district:
        params["filters[district]"] = clean_district
    return DATA_GOV_BASE_URL, params, {"User-Agent": user_agent}
