"use strict";

const test = require("node:test");
const assert = require("node:assert/strict");
const models = require("../api/v1/models");
const downloadModel = require("../api/v1/models/download");
const modelLicense = require("../api/v1/models/license");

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

test("model download requires an authenticated session", async () => {
  const res = response();
  await downloadModel({ method: "POST", headers: {}, body: { model_id: "glide_x2_half" } }, res);
  assert.equal(res.statusCode, 401);
  assert.equal(res.body.error.code, "AUTHENTICATION_REQUIRED");
});

test("model licence requires an authenticated session", async () => {
  const res = response();
  await modelLicense({ method: "GET", headers: {} }, res);
  assert.equal(res.statusCode, 401);
  assert.equal(res.body.error.code, "AUTHENTICATION_REQUIRED");
});

test("model endpoints reject unsupported methods", async () => {
  const catalogue = response();
  await models({ method: "POST", headers: {} }, catalogue);
  assert.equal(catalogue.statusCode, 405);
  assert.equal(catalogue.headers.Allow, "GET");

  const download = response();
  await downloadModel({ method: "GET", headers: {} }, download);
  assert.equal(download.statusCode, 405);
  assert.equal(download.headers.Allow, "POST");

  const license = response();
  await modelLicense({ method: "POST", headers: {} }, license);
  assert.equal(license.statusCode, 405);
  assert.equal(license.headers.Allow, "GET");
});
