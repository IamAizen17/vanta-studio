"use strict";

const { requireMethod, sendJson } = require("../../lib/http");
const {
  readBearerToken,
  verifySupabaseAccessToken
} = require("../../lib/supabase-auth");

module.exports = async function me(request, response) {
  if (!requireMethod(request, response, "GET")) {
    return;
  }

  const accessToken = readBearerToken(request);
  if (!accessToken) {
    sendJson(response, 401, {
      error: {
        code: "AUTHENTICATION_REQUIRED",
        message: "A valid bearer access token is required."
      }
    });
    return;
  }

  const result = await verifySupabaseAccessToken(accessToken);
  if (!result.ok) {
    const message = result.status === 401
      ? "The session is invalid or has expired."
      : "Authentication is temporarily unavailable.";

    sendJson(response, result.status, {
      error: { code: result.code, message }
    });
    return;
  }

  sendJson(response, 200, { user: result.user });
};
