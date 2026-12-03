"use strict";

const { requireMethod, sendJson } = require("../../lib/http");
const { authenticateRequest } = require("../../lib/supabase-auth");
const { supabaseUserRequest } = require("../../lib/supabase-rest");
const { validateProfilePatch } = require("../../lib/profile-validation");

module.exports = async function me(request, response) {
  if (request.method !== "GET" && request.method !== "PATCH") {
    response.setHeader("Allow", "GET, PATCH");
    sendJson(response, 405, {
      error: { code: "METHOD_NOT_ALLOWED", message: "This request method is not supported." }
    });
    return;
  }

  const auth = await authenticateRequest(request);
  if (!auth.ok) {
    sendJson(response, auth.status, {
      error: { code: auth.code, message: auth.message }
    });
    return;
  }

  if (request.method === "PATCH") {
    const validation = validateProfilePatch(request.body);
    if (!validation.ok) {
      sendJson(response, 400, {
        error: { code: validation.code, message: validation.message }
      });
      return;
    }

    const updates = validation.updates;

    const updated = await supabaseUserRequest(
      auth.accessToken,
      "profiles",
      { id: `eq.${auth.user.id}`, select: "id,email,display_name,avatar_url,role,created_at" },
      "PATCH",
      fetch,
      updates
    );

    if (!updated.ok || !updated.data?.[0]) {
      sendJson(response, updated.status === 401 ? 401 : 503, {
        error: { code: "PROFILE_UPDATE_UNAVAILABLE", message: "Your profile could not be updated right now." }
      });
      return;
    }

    sendJson(response, 200, { profile: updated.data[0] });
    return;
  }

  const profile = await supabaseUserRequest(auth.accessToken, "profiles", {
    select: "id,email,display_name,avatar_url,role,created_at",
    id: `eq.${auth.user.id}`,
    limit: "1"
  });

  if (!profile.ok) {
    sendJson(response, 503, {
      error: { code: "PROFILE_UNAVAILABLE", message: "Your account profile is temporarily unavailable." }
    });
    return;
  }

  sendJson(response, 200, {
    user: auth.user,
    profile: profile.data[0] || null
  });
};
