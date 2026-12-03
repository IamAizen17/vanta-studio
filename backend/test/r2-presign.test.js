"use strict";

const test = require("node:test");
const assert = require("node:assert/strict");
const { signR2GetObject } = require("../lib/r2-presign");

const config = {
  accountId: "account123",
  bucket: "vanta-models",
  accessKeyId: "access-key",
  secretAccessKey: "secret-key",
  now: new Date("2026-12-03T12:34:56.000Z")
};

test("creates a short-lived R2 S3-compatible signed GET URL", () => {
  const result = signR2GetObject("models/glide/Glide-x2-half.v1.onnx", config);
  const url = new URL(result.url);
  assert.equal(url.hostname, "account123.r2.cloudflarestorage.com");
  assert.equal(url.pathname, "/vanta-models/models/glide/Glide-x2-half.v1.onnx");
  assert.equal(url.searchParams.get("X-Amz-Expires"), "300");
  assert.match(url.searchParams.get("X-Amz-Signature"), /^[a-f0-9]{64}$/);
  assert.equal(result.expiresAt, "2026-12-03T12:39:56.000Z");
});

test("rejects missing storage credentials and unsafe object keys", () => {
  assert.throws(() => signR2GetObject("models/file.onnx", {}), /R2_NOT_CONFIGURED/);
  assert.throws(() => signR2GetObject("../private.onnx", config), /INVALID_OBJECT_KEY/);
  assert.throws(() => signR2GetObject("/private.onnx", config), /INVALID_OBJECT_KEY/);
});

test("rejects excessive signed URL expiration", () => {
  assert.throws(() => signR2GetObject("models/file.onnx", { ...config, expiresIn: 604801 }), /INVALID_EXPIRATION/);
});
