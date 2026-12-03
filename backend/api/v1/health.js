"use strict";

const { requireMethod, sendJson } = require("../../lib/http");

module.exports = function health(request, response) {
  if (!requireMethod(request, response, "GET")) {
    return;
  }

  sendJson(response, 200, {
    ok: true,
    service: "vanta-studio-api",
    apiVersion: 1
  });
};
