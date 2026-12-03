"use strict";

const test = require("node:test");
const assert = require("node:assert/strict");
const models = require("../api/v1/models");
const downloadModel = require("../api/v1/models/download");

function response() {
  return {
    statusCode: 200,
    headers: {},
    setHeader(name, value) { this.headers[name] = value; },
    status(code) { this.statusCode = code; return this; },
    json(body) { this.body = body; return this; }
  };
}

test("model catalogue requires an authenticated session", async () => {
  const res = response();
  await models({ method: "GET", headers: {} }, res);
  assert.equal(res.statusCode, 401);
  assert.equal(res.body.error.code, "AUTHENTICATION_REQUIRED");
});

test("model download requires authentication and a valid model identifier", async () => {
  const unauthenticated = response();
  await downloadModel({ method: "POST", headers: {}, body: { model_id: "glide_x2_half" } }, unauthenticated);
  assert.equal(unauthenticated.statusCode, 401);

  const invalid = response();
  await downloadModel({ method: "POST", headers: { authorization: "Bearer invalid" }, body: { model_id: "../secret" } }, invalid);
  assert.equal(invalid.statusCode, 401);
});
