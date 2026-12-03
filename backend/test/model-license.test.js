"use strict";

const test = require("node:test");
const assert = require("node:assert/strict");
const crypto = require("node:crypto");
const { createSignedModelLicense, OFFLINE_LEASE_SECONDS } = require("../lib/model-license");

function keys() {
  return crypto.generateKeyPairSync("ed25519");
}

test("signed model license binds subject and allowed models", () => {
  const pair = keys();
  const now = Date.UTC(2026, 11, 3);
  const result = createSignedModelLicense({
    userId: "user-123",
    claims: {
      role: "user",
      pro_active: true,
      pro_expires_at: new Date(now + 5 * 60 * 60 * 1000).toISOString(),
      free_model_ids: ["free_one"],
      pro_model_ids: ["pro_one"],
      special_model_ids: ["special_one"],
      admin_model_ids: []
    },
    privateKey: pair.privateKey,
    now
  });
  const [payload, signature] = result.token.split(".");
  assert.equal(crypto.verify(null, Buffer.from(payload), pair.publicKey, Buffer.from(signature, "base64url")), true);
  const decoded = JSON.parse(Buffer.from(payload, "base64url").toString("utf8"));
  assert.equal(decoded.subject, "user-123");
  assert.deepEqual(decoded.allowed_model_ids, ["free_one", "pro_one", "special_one"]);
  assert.equal(decoded.expires_at, Math.floor(now / 1000) + 5 * 60 * 60);
});

test("free license has a bounded offline lease", () => {
  const pair = keys();
  const now = Date.UTC(2026, 11, 3);
  const result = createSignedModelLicense({
    userId: "user-456",
    claims: {
      role: "user",
      pro_active: false,
      free_model_ids: ["free_one"],
      pro_model_ids: [],
      special_model_ids: [],
      admin_model_ids: []
    },
    privateKey: pair.privateKey,
    now
  });
  assert.equal(result.payload.expires_at - result.payload.issued_at, OFFLINE_LEASE_SECONDS);
  assert.deepEqual(result.payload.allowed_model_ids, ["free_one"]);
});

test("admin license includes all server-authorized model IDs", () => {
  const pair = keys();
  const result = createSignedModelLicense({
    userId: "admin-1",
    claims: {
      role: "admin",
      free_model_ids: ["free_one"],
      pro_model_ids: [],
      special_model_ids: [],
      admin_model_ids: ["free_one", "pro_one", "special_one"]
    },
    privateKey: pair.privateKey
  });
  assert.deepEqual(result.payload.allowed_model_ids, ["free_one", "pro_one", "special_one"]);
  assert.equal(result.payload.role, "admin");
});
