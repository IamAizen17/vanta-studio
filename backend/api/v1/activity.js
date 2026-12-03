"use strict";

const { requireMethod, sendJson } = require("../../lib/http");
const { authenticateRequest } = require("../../lib/supabase-auth");
const { supabaseAdminRPC } = require("../../lib/supabase-rest");

module.exports = async function activity(request, response) {
  if (!requireMethod(request, response, "POST")) return;

  const auth = await authenticateRequest(request);
  if (!auth.ok) {
    sendJson(response, auth.status, {
      error: { code: auth.code, message: auth.message }
    });
    return;
  }

  const result = await supabaseAdminRPC("record_app_activity", {
    actor_id: auth.user.id
  });

  if (!result.ok) {
    sendJson(response, 503, {
      error: { code: "ACTIVITY_UNAVAILABLE", message: "Account activity could not be recorded." }
    });
    return;
  }

  sendJson(response, 200, result.data);
};
