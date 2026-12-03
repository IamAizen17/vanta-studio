"use strict";

const { requireMethod, sendJson } = require("../../lib/http");
const { authenticateRequest } = require("../../lib/supabase-auth");
const { supabaseUserRequest } = require("../../lib/supabase-rest");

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
    const body = request.body;
    if (!body || typeof body !== "object" || Array.isArray(body)) {
      sendJson(response, 400, {
        error: { code: "INVALID_REQUEST_BODY", message: "A JSON object is required." }
      });
      return;
    }

    const keys = Object.keys(body);
    if (keys.length === 0 || keys.some(key => !["display_name", "avatar_url"].includes(key))) {
      sendJson(response, 400, {
        error: { code: "INVALID_PROFILE_FIELDS", message: "Only display_name and avatar_url can be updated." }
      });
      return;
    }

    const updates = {};
    if (Object.hasOwn(body, "display_name")) {
      if (body.display_name !== null && typeof body.display_name !== "string") {
        sendJson(response, 400, {
          error: { code: "INVALID_DISPLAY_NAME", message: "Display name must be a string or null." }
        });
        return;
      }
      const name = typeof body.display_name === "string" ? body.display_name.trim() : null;
      if (name !== null && (name.length === 0 || name.length > 80)) {
        sendJson(response, 400, {
          error: { code: "INVALID_DISPLAY_NAME", message: "Display name must contain between 1 and 80 characters." }
        });
        return;
      }
      updates.display_name = name;
    }

    if (Object.hasOwn(body, "avatar_url")) {
      if (body.avatar_url !== null && typeof body.avatar_url !== "string") {
        sendJson(response, 400, {
          error: { code: "INVALID_AVATAR_URL", message: "Avatar URL must be a string or null." }
        });
        return;
      }
      if (body.avatar_url !== null) {
        let avatar;
        try {
          avatar = new URL(body.avatar_url);
        } catch {
          avatar = null;
        }
        if (!avatar || avatar.protocol !== "https:" || avatar.username || avatar.password || body.avatar_url.length > 2048) {
          sendJson(response, 400, {
            error: { code: "INVALID_AVATAR_URL", message: "Avatar URL must be a valid HTTPS URL." }
          });
          return;
        }
        updates.avatar_url = avatar.toString();
      } else {
        updates.avatar_url = null;
      }
    }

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
