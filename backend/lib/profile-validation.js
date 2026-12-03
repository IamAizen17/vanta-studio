"use strict";

function validateProfilePatch(body) {
  if (!body || typeof body !== "object" || Array.isArray(body)) {
    return { ok: false, code: "INVALID_REQUEST_BODY", message: "A JSON object is required." };
  }

  const keys = Object.keys(body);
  if (keys.length === 0 || keys.some(key => !["display_name", "avatar_url"].includes(key))) {
    return {
      ok: false,
      code: "INVALID_PROFILE_FIELDS",
      message: "Only display_name and avatar_url can be updated."
    };
  }

  const updates = {};
  if (Object.hasOwn(body, "display_name")) {
    if (body.display_name !== null && typeof body.display_name !== "string") {
      return {
        ok: false,
        code: "INVALID_DISPLAY_NAME",
        message: "Display name must be a string or null."
      };
    }

    const name = typeof body.display_name === "string" ? body.display_name.trim() : null;
    if (name !== null && (name.length === 0 || Array.from(name).length > 80)) {
      return {
        ok: false,
        code: "INVALID_DISPLAY_NAME",
        message: "Display name must contain between 1 and 80 characters."
      };
    }
    updates.display_name = name;
  }

  if (Object.hasOwn(body, "avatar_url")) {
    if (body.avatar_url !== null && typeof body.avatar_url !== "string") {
      return {
        ok: false,
        code: "INVALID_AVATAR_URL",
        message: "Avatar URL must be a string or null."
      };
    }

    if (body.avatar_url !== null) {
      let avatar;
      try {
        avatar = new URL(body.avatar_url);
      } catch {
        avatar = null;
      }

      if (!avatar || avatar.protocol !== "https:" || avatar.username || avatar.password || body.avatar_url.length > 2048) {
        return {
          ok: false,
          code: "INVALID_AVATAR_URL",
          message: "Avatar URL must be a valid HTTPS URL."
        };
      }
      updates.avatar_url = avatar.toString();
    } else {
      updates.avatar_url = null;
    }
  }

  return { ok: true, updates };
}

module.exports = { validateProfilePatch };
