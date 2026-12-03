"use strict";

const { requireMethod, sendJson } = require("../../../lib/http");
const { authenticateRequest } = require("../../../lib/supabase-auth");
const { supabaseAdminRPC } = require("../../../lib/supabase-rest");

module.exports = async function adminOverview(request, response) {
  if (!requireMethod(request, response, "GET")) return;

  const auth = await authenticateRequest(request);
  if (!auth.ok) {
    sendJson(response, auth.status, {
      error: { code: auth.code, message: auth.message }
    });
    return;
  }

  const result = await supabaseAdminRPC("admin_overview", {
    actor_id: auth.user.id
  });

  if (!result.ok) {
    if (result.status === 403) {
      sendJson(response, 403, {
        error: { code: "FORBIDDEN", message: "Administrator access is required." }
      });
      return;
    }

    sendJson(response, 503, {
      error: {
        code: "ADMIN_ANALYTICS_UNAVAILABLE",
        message: "Administrator analytics are temporarily unavailable."
      }
    });
    return;
  }

  sendJson(response, 200, result.data);
};
