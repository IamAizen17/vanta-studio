"use strict";

const test = require("node:test");
const assert = require("node:assert/strict");
const {
  supabaseAdminRPC,
  supabaseAdminRequest,
  supabaseUserRequest
} = require("../lib/supabase-rest");

test("user REST requests use the caller's access token and anon key", async () => {
  const previousURL = process.env.SUPABASE_URL;
  const previousAnonKey = process.env.SUPABASE_ANON_KEY;
  process.env.SUPABASE_URL = "https://project.supabase.co";
  process.env.SUPABASE_ANON_KEY = "anon-key";
  try {
    const result = await supabaseUserRequest(
      "user-access-token",
      "profiles",
      { select: "id,role", id: "eq.user-1" },
      "GET",
      async (url, options) => {
        assert.equal(new URL(url).pathname, "/rest/v1/profiles");
        assert.equal(new URL(url).searchParams.get("id"), "eq.user-1");
        assert.equal(options.headers.apikey, "anon-key");
        assert.equal(options.headers.Authorization, "Bearer user-access-token");
        return new Response(JSON.stringify([{ id: "user-1", role: "user" }]), { status: 200 });
      }
    );

    assert.deepEqual(result.data, [{ id: "user-1", role: "user" }]);
  } finally {
    if (previousURL === undefined) delete process.env.SUPABASE_URL;
    else process.env.SUPABASE_URL = previousURL;
    if (previousAnonKey === undefined) delete process.env.SUPABASE_ANON_KEY;
    else process.env.SUPABASE_ANON_KEY = previousAnonKey;
  }
});

test("admin REST access fails closed without service role key", async () => {
  const previous = process.env.SUPABASE_SERVICE_ROLE_KEY;
  delete process.env.SUPABASE_SERVICE_ROLE_KEY;
  process.env.SUPABASE_URL = "https://project.supabase.co";
  process.env.SUPABASE_ANON_KEY = "anon-key";
  try {
    const result = await supabaseAdminRequest("profiles", { select: "id" }, "GET", async () => {
      throw new Error("fetch must not run");
    });
    assert.deepEqual(result, {
      ok: false,
      status: 503,
      code: "SUPABASE_ADMIN_NOT_CONFIGURED"
    });
  } finally {
    if (previous !== undefined) process.env.SUPABASE_SERVICE_ROLE_KEY = previous;
  }
});

test("admin REST requests use service role only on the server", async () => {
  const previous = process.env.SUPABASE_SERVICE_ROLE_KEY;
  process.env.SUPABASE_URL = "https://project.supabase.co";
  process.env.SUPABASE_ANON_KEY = "anon-key";
  process.env.SUPABASE_SERVICE_ROLE_KEY = "service-secret";
  try {
    const result = await supabaseAdminRequest("profiles", { select: "id" }, "GET", async (_url, options) => {
      assert.equal(options.headers.apikey, "service-secret");
      assert.equal(options.headers.Authorization, "Bearer service-secret");
      return new Response(JSON.stringify([{ id: "user-1" }]), {
        status: 200,
        headers: { "Content-Range": "0-0/1" }
      });
    });
    assert.equal(result.ok, true);
    assert.equal(result.count, 1);
  } finally {
    if (previous === undefined) delete process.env.SUPABASE_SERVICE_ROLE_KEY;
    else process.env.SUPABASE_SERVICE_ROLE_KEY = previous;
  }
});

test("admin RPC uses a server-only service role and JSON POST body", async () => {
  const previous = process.env.SUPABASE_SERVICE_ROLE_KEY;
  process.env.SUPABASE_URL = "https://project.supabase.co";
  process.env.SUPABASE_ANON_KEY = "anon-key";
  process.env.SUPABASE_SERVICE_ROLE_KEY = "server-secret";
  try {
    const result = await supabaseAdminRPC("admin_overview", { actor_id: "user-1" }, async (url, options) => {
      assert.equal(new URL(url).pathname, "/rest/v1/rpc/admin_overview");
      assert.equal(options.method, "POST");
      assert.equal(options.headers.apikey, "server-secret");
      assert.deepEqual(JSON.parse(options.body), { actor_id: "user-1" });
      return new Response(JSON.stringify({ users: { total: 12 } }), { status: 200 });
    });
    assert.equal(result.ok, true);
    assert.deepEqual(result.data, { users: { total: 12 } });
  } finally {
    if (previous === undefined) delete process.env.SUPABASE_SERVICE_ROLE_KEY;
    else process.env.SUPABASE_SERVICE_ROLE_KEY = previous;
  }
});

test("user REST mutations send JSON with the caller's bearer token", async () => {
  const previousURL = process.env.SUPABASE_URL;
  const previousAnonKey = process.env.SUPABASE_ANON_KEY;
  process.env.SUPABASE_URL = "https://project.supabase.co";
  process.env.SUPABASE_ANON_KEY = "anon-key";
  try {
    const result = await supabaseUserRequest(
      "user-access-token",
      "profiles",
      { id: "eq.user-1", select: "id,display_name" },
      "PATCH",
      async (url, options) => {
        assert.equal(new URL(url).pathname, "/rest/v1/profiles");
        assert.equal(options.method, "PATCH");
        assert.equal(options.headers.Authorization, "Bearer user-access-token");
        assert.equal(options.headers.Prefer, "return=representation");
        assert.equal(options.headers["Content-Type"], "application/json");
        assert.deepEqual(JSON.parse(options.body), { display_name: "Updated" });
        return new Response(JSON.stringify([{ id: "user-1", display_name: "Updated" }]), { status: 200 });
      },
      { display_name: "Updated" }
    );
    assert.equal(result.ok, true);
    assert.equal(result.data[0].display_name, "Updated");
  } finally {
    if (previousURL === undefined) delete process.env.SUPABASE_URL;
    else process.env.SUPABASE_URL = previousURL;
    if (previousAnonKey === undefined) delete process.env.SUPABASE_ANON_KEY;
    else process.env.SUPABASE_ANON_KEY = previousAnonKey;
  }
});
