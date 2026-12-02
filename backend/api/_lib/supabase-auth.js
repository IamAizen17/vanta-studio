"use strict";

async function verifySupabaseAccessToken(
  accessToken,
  {
    supabaseURL = process.env.SUPABASE_URL,
    supabaseAnonKey = process.env.SUPABASE_ANON_KEY,
    fetchImpl = fetch
  } = {}
) {
  if (!supabaseURL || !supabaseAnonKey) {
    return { ok: false, status: 503, code: "AUTH_NOT_CONFIGURED" };
  }

  let endpoint;
  try {
    endpoint = new URL("/auth/v1/user", supabaseURL);
    if (endpoint.protocol !== "https:" && endpoint.hostname !== "localhost") {
      return { ok: false, status: 503, code: "AUTH_CONFIGURATION_INVALID" };
    }
  } catch {
    return { ok: false, status: 503, code: "AUTH_CONFIGURATION_INVALID" };
  }

  try {
    const upstream = await fetchImpl(endpoint, {
      method: "GET",
      headers: {
        apikey: supabaseAnonKey,
        Authorization: `Bearer ${accessToken}`,
        Accept: "application/json"
      },
      signal: AbortSignal.timeout(8000)
    });

    if (upstream.status === 401 || upstream.status === 403) {
      return { ok: false, status: 401, code: "INVALID_SESSION" };
    }

    if (!upstream.ok) {
      return { ok: false, status: 503, code: "AUTH_PROVIDER_UNAVAILABLE" };
    }

    const user = await upstream.json();
    if (!user || typeof user.id !== "string" || user.id.length === 0) {
      return { ok: false, status: 401, code: "INVALID_SESSION" };
    }

    return {
      ok: true,
      user: {
        id: user.id,
        email: typeof user.email === "string" ? user.email : null
      }
    };
  } catch {
    return { ok: false, status: 503, code: "AUTH_PROVIDER_UNAVAILABLE" };
  }
}

function readBearerToken(request) {
  const header = request.headers.authorization;
  if (typeof header !== "string") {
    return null;
  }

  const match = /^Bearer ([A-Za-z0-9._~-]+)$/i.exec(header.trim());
  return match ? match[1] : null;
}

module.exports = { readBearerToken, verifySupabaseAccessToken };
