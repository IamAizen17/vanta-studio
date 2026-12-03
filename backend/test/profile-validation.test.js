"use strict";

const test = require("node:test");
const assert = require("node:assert/strict");
const { validateProfilePatch } = require("../lib/profile-validation");

test("profile patch rejects non-object and empty bodies", () => {
  assert.equal(validateProfilePatch(null).code, "INVALID_REQUEST_BODY");
  assert.equal(validateProfilePatch([]).code, "INVALID_REQUEST_BODY");
  assert.equal(validateProfilePatch({}).code, "INVALID_PROFILE_FIELDS");
});

test("profile patch only accepts editable profile fields", () => {
  const result = validateProfilePatch({ role: "admin" });
  assert.equal(result.ok, false);
  assert.equal(result.code, "INVALID_PROFILE_FIELDS");
});

test("profile patch trims and validates display names", () => {
  assert.deepEqual(validateProfilePatch({ display_name: "  Toxxic  " }), {
    ok: true,
    updates: { display_name: "Toxxic" }
  });
  assert.deepEqual(validateProfilePatch({ display_name: null }), {
    ok: true,
    updates: { display_name: null }
  });
  assert.equal(validateProfilePatch({ display_name: "   " }).ok, false);
  assert.equal(validateProfilePatch({ display_name: "x".repeat(81) }).ok, false);
  assert.equal(validateProfilePatch({ display_name: 12 }).ok, false);
});

test("profile patch accepts only safe HTTPS avatar URLs", () => {
  assert.deepEqual(validateProfilePatch({ avatar_url: "https://cdn.example.com/avatar.png" }), {
    ok: true,
    updates: { avatar_url: "https://cdn.example.com/avatar.png" }
  });
  assert.equal(validateProfilePatch({ avatar_url: "http://cdn.example.com/a.png" }).ok, false);
  assert.equal(validateProfilePatch({ avatar_url: "javascript:alert(1)" }).ok, false);
  assert.equal(validateProfilePatch({ avatar_url: "https://user:pass@example.com/a.png" }).ok, false);
  assert.deepEqual(validateProfilePatch({ avatar_url: null }), {
    ok: true,
    updates: { avatar_url: null }
  });
});

test("profile patch rejects unknown or mixed privilege fields", () => {
  const result = validateProfilePatch({ display_name: "User", plan: "pro" });
  assert.equal(result.ok, false);
  assert.equal(result.code, "INVALID_PROFILE_FIELDS");
});
