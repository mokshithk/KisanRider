const DATA_GOV_BASE_URL =
  'https://api.data.gov.in/resource/9ef84268-d588-465a-a308-a864a43d0070';

export default async function handler(req, res) {
  if (req.method !== 'GET') {
    res.setHeader('Allow', 'GET');
    return res.status(405).json({ error: 'Method not allowed' });
  }

  const rawHeaderKey = req.headers['x-data-gov-api-key'];
  const headerKey = Array.isArray(rawHeaderKey) ? rawHeaderKey[0] : rawHeaderKey;
  const apiKey = (process.env.DATA_GOV_API_KEY || headerKey || '').trim();
  if (!apiKey) {
    return res.status(500).json({ error: 'DATA_GOV_API_KEY is not configured' });
  }

  const rawLimit = Number(req.query.limit ?? 500);
  const limit = Number.isFinite(rawLimit)
    ? Math.min(Math.max(Math.trunc(rawLimit), 1), 500)
    : 500;

  const params = new URLSearchParams({
    'api-key': apiKey,
    format: 'json',
    limit: String(limit),
    'filters[state.keyword]': 'Karnataka',
  });

  const district =
    typeof req.query.district === 'string' ? req.query.district.trim() : '';
  if (district) {
    params.set('filters[district]', district);
  }

  try {
    const upstream = await fetch(`${DATA_GOV_BASE_URL}?${params.toString()}`, {
      headers: { 'User-Agent': 'KisanRiderApp/1.0' },
      signal: AbortSignal.timeout(15000),
    });

    const text = await upstream.text();
    if (!upstream.ok) {
      return res.status(upstream.status).json({
        error: 'Upstream Data.gov.in error',
        status: upstream.status,
        detail: text.slice(0, 300),
      });
    }

    const payload = JSON.parse(text);
    res.setHeader('Cache-Control', 's-maxage=300, stale-while-revalidate=600');
    return res.status(200).json(payload);
  } catch (err) {
    return res.status(502).json({
      error: 'Failed to reach Data.gov.in from Mumbai relay',
      detail: err?.message || String(err),
    });
  }
}
