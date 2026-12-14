# Strava OAuth Token Exchange Proxy Guide

Strava's `POST https://www.strava.com/oauth/token` endpoint requires a `client_secret`, which **must never be shipped inside frontend Flutter Web code**. Use either lightweight proxy below (or paste your own credentials temporarily in Local Dev Mode inside Chrome `localStorage`).

---

## Option A: Google Apps Script Web App Proxy (Free, Zero Infra)

1. Go to [script.google.com](https://script.google.com) → **New project**.
2. Open **Project Settings → Script Properties** and add:
   - `STRAVA_CLIENT_ID` = `<your Strava Client ID>`
   - `STRAVA_CLIENT_SECRET` = `<your Strava Client Secret>`
3. Replace `Code.gs` with:

```javascript
function doPost(e) {
  try {
    const body = JSON.parse((e && e.postData && e.postData.contents) || '{}');
    const props = PropertiesService.getScriptProperties();
    const clientId = props.getProperty('STRAVA_CLIENT_ID');
    const clientSecret = props.getProperty('STRAVA_CLIENT_SECRET');

    if (!clientId || !clientSecret) {
      return jsonOut({ error: 'Missing STRAVA_CLIENT_ID or STRAVA_CLIENT_SECRET script properties' });
    }

    const payload = {
      client_id: clientId,
      client_secret: clientSecret,
      grant_type: body.grant_type || 'authorization_code',
    };
    if (body.code) payload.code = body.code;
    if (body.refresh_token) payload.refresh_token = body.refresh_token;

    const resp = UrlFetchApp.fetch('https://www.strava.com/oauth/token', {
      method: 'post',
      contentType: 'application/json',
      payload: JSON.stringify(payload),
      muteHttpExceptions: true,
    });
    return ContentService.createTextOutput(resp.getContentText())
      .setMimeType(ContentService.MimeType.JSON);
  } catch (err) {
    return jsonOut({ error: String(err) });
  }
}

function jsonOut(obj) {
  return ContentService.createTextOutput(JSON.stringify(obj))
    .setMimeType(ContentService.MimeType.JSON);
}
```

4. Click **Deploy → New deployment → Web app**:
   - **Execute as:** Me
   - **Who has access:** Anyone
5. Copy the `/exec` URL and paste it into **Connect Watch → Strava → Token Exchange Proxy URL** in Continuous Fitness OS.

> **Note on Google Apps Script CORS in Chrome:** Apps Script redirects `/exec` responses (`302`). If Chrome blocks the cross-origin response in your environment, use Option B (Cloudflare Worker), which explicitly sets `Access-Control-Allow-Origin`.

---

## Option B: Cloudflare Worker Proxy (Recommended for Production CORS)

```javascript
export default {
  async fetch(request, env) {
    const cors = {
      'Access-Control-Allow-Origin': '*',
      'Access-Control-Allow-Methods': 'POST, OPTIONS',
      'Access-Control-Allow-Headers': 'Content-Type',
    };

    if (request.method === 'OPTIONS') {
      return new Response(null, { status: 204, headers: cors });
    }
    if (request.method !== 'POST') {
      return new Response('Method Not Allowed', { status: 405, headers: cors });
    }

    const body = await request.json();
    const upstream = await fetch('https://www.strava.com/oauth/token', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        client_id: env.STRAVA_CLIENT_ID,
        client_secret: env.STRAVA_CLIENT_SECRET,
        grant_type: body.grant_type || 'authorization_code',
        ...(body.code ? { code: body.code } : {}),
        ...(body.refresh_token ? { refresh_token: body.refresh_token } : {}),
      }),
    });

    const text = await upstream.text();
    return new Response(text, {
      status: upstream.status,
      headers: { ...cors, 'Content-Type': 'application/json' },
    });
  },
};
```

Set secrets via Wrangler:

```bash
npx wrangler secret put STRAVA_CLIENT_ID
npx wrangler secret put STRAVA_CLIENT_SECRET
npx wrangler deploy
```

---

## Strava Developer App Settings

In [strava.com/settings/api](https://www.strava.com/settings/api):
- Set **Authorization Callback Domain** to `localhost` for local testing (`flutter run -d chrome --web-port=53546`).
- Continuous Fitness OS automatically uses `Uri.base.origin` (e.g., `http://localhost:53546`) as the `redirect_uri`.
