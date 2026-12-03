"use strict";

const test = require("node:test");
const assert = require("node:assert/strict");
const {
  authenticateRequest,
  readBearerToken,
  verifySupabaseAccessToken
} = require("../lib/supabase-auth");

test("reads a well-formed bearer token", () => {
  assert.equal(
    readBearerToken({ headers: { authorization: "Bearer eyJhbGciOi.test-token" } }),
    "eyJhbGciOi.test-token"
  );
});

test("rejects missing and malformed bearer tokens", () => {
  assert.equal(readBearerToken({ headers: {} }), null);
  assert.equal(readBearerToken({ headers: { authorization: "Basic abc" } }), null);
  assert.equal(readBearerToken({ headers: { authorization: "Bearer token with spaces" } }), null);
});

test("fails closed when Supabase configuration is missing", async () => {
  const result = await verifySupabaseAccessToken("token", {
    supabaseURL: "",
    supabaseAnonKey: "",
    fetchImpl: async () => {
      throw new Error("fetch must not run");
    }
  });

  assert.deepEqual(result, {
    ok: false,
    status: 503,
    code: "AUTH_NOT_CONFIGURED"
  });
});

test("validates tokens through the Supabase Auth user endpoint", async () => {
  let captured;
  const result = await verifySupabaseAccessToken("access-token", {
    supabaseURL: "https://project.supabase.co",
    supabaseAnonKey: "public-anon-key",
    fetchImpl: async (url, options) => {
      captured = { url: String(url), options };
      return new Response(JSON.stringify({
        id: "user-123",
        email: "user@example.com",
        app_metadata: { role: "admin" }
      }), { status: 200, headers: { "Content-Type": "application/json" } });
    }
  });

  assert.equal(captured.url, "https://project.supabase.co/auth/v1/user");
  assert.equal(captured.options.headers.Authorization, "Bearer access-token");
  assert.deepEqual(result, {
    ok: true,
    user: { id: "user-123", email: "user@example.com" }
  });
});

test("maps invalid Supabase sessions to 401 without trusting client metadata", async () => {
  const result = await verifySupabaseAccessToken("expired", {
    supabaseURL: "https://project.supabase.co",
    supabaseAnonKey: "public-anon-key",
    fetchImpl: async () => new Response("unauthorized", { status: 401 })
  });

  assert.deepEqual(result, {
    ok: false,
    status: 401,
    code: "INVALID_SESSION"
  });
});

test("fails closed when Supabase is unavailable", async () => {
  const result = await verifySupabaseAccessToken("token", {
    supabaseURL: "https://project.supabase.co",
    supabaseAnonKey: "public-anon-key",
    fetchImpl: async () => new Response("unavailable", { status: 503 })
  });

  assert.deepEqual(result, {
    ok: false,
    status: 503,
    code: "AUTH_PROVIDER_UNAVAILABLE"
  });
});

test("authenticateRequest rejects missing credentials", async () => {
  const result = await authenticateRequest({ headers: {} });
  assert.equal(result.ok, false);
  assert.equal(result.status, 401);
  assert.equal(result.code, "AUTHENTICATION_REQUIRED");
});

test("authenticateRequest returns verified user and access token", async () => {
  const result = await authenticateRequest(
    { headers: { authorization: "Bearer valid-token" } },
    {
      supabaseURL: "https://project.supabase.co",
      supabaseAnonKey: "anon-key",
      fetchImpl: async () => new Response(JSON.stringify({
        id: "verified-user",
        email: "verified@example.com"
      }), { status: 200 })
    }
  );

  assert.equal(result.ok, true);
  assert.equal(result.user.id, "verified-user");
  assert.equal(result.accessToken, "valid-token");
});
