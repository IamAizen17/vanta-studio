"use strict";

function setSecurityHeaders(response) {
  response.setHeader("Cache-Control", "no-store");
  response.setHeader("X-Content-Type-Options", "nosniff");
  response.setHeader("Referrer-Policy", "no-referrer");
}

function sendJson(response, statusCode, body) {
  setSecurityHeaders(response);
  response.status(statusCode).json(body);
}

function requireMethod(request, response, method) {
  if (request.method === method) {
    return true;
  }

  response.setHeader("Allow", method);
  sendJson(response, 405, {
    error: {
      code: "METHOD_NOT_ALLOWED",
      message: "This request method is not supported."
    }
  });
  return false;
}

module.exports = { sendJson, requireMethod };
