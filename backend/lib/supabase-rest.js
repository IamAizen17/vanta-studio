"use strict";

function getConfig() {
  const url = process.env.SUPABASE_URL;
  const anonKey = process.env.SUPABASE_ANON_KEY;
  const serviceRoleKey = process.env.SUPABASE_SERVICE_ROLE_KEY;

  if (!url || !anonKey) {
    return { ok: false, code: "SUPABASE_NOT_CONFIGURED" };
  }

  try {
    const base = new URL(url);
    if (base.protocol !== "https:" && base.hostname !== "localhost") {
      return { ok: false, code: "SUPABASE_CONFIGURATION_INVALID" };
    }
    return { ok: true, base, anonKey, serviceRoleKey };
  } catch {
    return { ok: false, code: "SUPABASE_CONFIGURATION_INVALID" };
  }
}

function queryString(query) {
  const params = new URLSearchParams();
  for (const [key, value] of Object.entries(query || {})) {
    if (typeof value === "string") params.set(key, value);
  }
  return params.toString();
}

async function request(endpoint, headers, method = "GET", fetchImpl = fetch, body) {
  try {
    const response = await fetchImpl(endpoint, {
      method,
      headers: body === undefined ? headers : { ...headers, "Content-Type": "application/json" },
      body: body === undefined ? undefined : JSON.stringify(body),
      signal: AbortSignal.timeout(8000)
    });

    if (!response.ok) {
      return { ok: false, status: response.status };
    }

    const countHeader = response.headers.get("content-range");
    const countPart = countHeader?.split("/")[1];
    const count = countPart && countPart !== "*" ? Number(countPart) : null;
    if (method === "HEAD" || response.status === 204) {
      return { ok: true, data: [], count };
    }

    const data = await response.json();
    return { ok: true, data, count };
  } catch {
    return { ok: false, status: 503 };
  }
}

async function supabaseUserRequest(accessToken, table, query, method = "GET", fetchImpl = fetch, body) {
  const config = getConfig();
  if (!config.ok) return { ok: false, status: 503, code: config.code };

  const endpoint = new URL(`/rest/v1/${encodeURIComponent(table)}?${queryString(query)}`, config.base);
  const headers = {
    apikey: config.anonKey,
    Authorization: `Bearer ${accessToken}`,
    Accept: "application/json"
  };
  if (body !== undefined) headers.Prefer = "return=representation";
  return request(endpoint, headers, method, fetchImpl, body);
}

async function supabaseAdminRPC(functionName, payload, fetchImpl = fetch) {
  const config = getConfig();
  if (!config.ok || !config.serviceRoleKey) {
    return { ok: false, status: 503, code: "SUPABASE_ADMIN_NOT_CONFIGURED" };
  }

  if (!/^[a-z][a-z0-9_]{0,62}$/.test(functionName)) {
    return { ok: false, status: 400, code: "INVALID_RPC_NAME" };
  }

  const endpoint = new URL(`/rest/v1/rpc/${functionName}`, config.base);
  return request(endpoint, {
    apikey: config.serviceRoleKey,
    Authorization: `Bearer ${config.serviceRoleKey}`,
    Accept: "application/json"
  }, "POST", fetchImpl, payload);
}

async function supabaseAdminRequest(table, query, method = "GET", fetchImpl = fetch) {
  const config = getConfig();
  if (!config.ok || !config.serviceRoleKey) {
    return { ok: false, status: 503, code: "SUPABASE_ADMIN_NOT_CONFIGURED" };
  }

  const endpoint = new URL(`/rest/v1/${encodeURIComponent(table)}?${queryString(query)}`, config.base);
  const prefer = "count=exact";
  return request(endpoint, {
    apikey: config.serviceRoleKey,
    Authorization: `Bearer ${config.serviceRoleKey}`,
    Accept: "application/json",
    Prefer: prefer
  }, method, fetchImpl);
}

module.exports = { supabaseAdminRPC, supabaseAdminRequest, supabaseUserRequest };
