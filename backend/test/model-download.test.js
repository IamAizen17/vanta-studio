"use strict";

const test = require("node:test");
const assert = require("node:assert/strict");
const downloadModel = require("../api/v1/models/download");

function createResponse() {
  return {
    headers: {},
    statusCode: null,
    body: null,
    setHeader(name, value) { this.headers[name] = value; },
    status(code) { this.statusCode = code; return this; },
    json(value) { this.body = value; return this; }
  };
}

test("model download endpoint rejects unauthenticated requests before database access", async () => {
  const response = createResponse();
  await downloadModel({
    method: "POST",
    headers: {},
    body: { model_id: "frame-interpolation-glide-x2-half-v1" }
  }, response);
  assert.equal(response.statusCode, 401);
  assert.equal(response.body.error.code, "AUTHENTICATION_REQUIRED");
});

test("model download endpoint rejects unsupported methods", async () => {
  const response = createResponse();
  await downloadModel({ method: "GET", headers: {} }, response);
  assert.equal(response.statusCode, 405);
  assert.equal(response.headers.Allow, "POST");
});
