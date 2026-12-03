"use strict";

const { requireMethod, sendJson } = require("../../../lib/http");
const { authenticateRequest } = require("../../../lib/supabase-auth");
const { supabaseAdminRPC } = require("../../../lib/supabase-rest");

function readBoundedInteger(value, fallback, maximum) {
  if (value === undefined) return fallback;
  const parsed = Number(value);
  if (!Number.isSafeInteger(parsed) || parsed < 0 || parsed > maximum) return null;
  return parsed;
}

module.exports = async function adminAudit(request, response) {
  if (!requireMethod(request, response, "GET")) return;

  const auth = await authenticateRequest(request);
  if (!auth.ok) {
    sendJson(response, auth.status, {
      error: { code: auth.code, message: auth.message }
    });
    return;
  }

  const limit = readBoundedInteger(request.query?.limit, 50, 100);
  const offset = readBoundedInteger(request.query?.offset, 0, 10000);
  if (limit === null || limit === 0 || offset === null) {
    sendJson(response, 400, {
      error: { code: "INVALID_PAGINATION", message: "Limit must be 1-100 and offset must be 0-10000." }
    });
    return;
  }

  const result = await supabaseAdminRPC("admin_audit_page", {
    actor_id: auth.user.id,
    page_size: limit,
    page_offset: offset
  });

  if (!result.ok) {
    sendJson(response, result.status === 403 ? 403 : 503, {
      error: {
        code: result.status === 403 ? "FORBIDDEN" : "ADMIN_AUDIT_UNAVAILABLE",
        message: result.status === 403
          ? "Administrator access is required."
          : "Administrator audit records are temporarily unavailable."
      }
    });
    return;
  }

  sendJson(response, 200, result.data);
};
