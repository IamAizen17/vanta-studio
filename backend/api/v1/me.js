"use strict";

const { requireMethod, sendJson } = require("../../lib/http");
const { authenticateRequest } = require("../../lib/supabase-auth");
const { supabaseUserRequest } = require("../../lib/supabase-rest");

module.exports = async function me(request, response) {
  if (!requireMethod(request, response, "GET")) return;

  const auth = await authenticateRequest(request);
  if (!auth.ok) {
    sendJson(response, auth.status, {
      error: { code: auth.code, message: auth.message }
    });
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
