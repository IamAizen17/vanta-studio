"use strict";

const { sendJson, requireMethod } = require("../../../lib/http");
const { authenticateRequest } = require("../../../lib/supabase-auth");
const { supabaseAdminRPC } = require("../../../lib/supabase-rest");
const { createSignedModelLicense } = require("../../../lib/model-license");

module.exports = async function modelLicense(request, response) {
  if (!requireMethod(request, response, "GET")) return;

  const auth = await authenticateRequest(request);
  if (!auth.ok) {
    sendJson(response, auth.status, {
      error: { code: auth.code, message: auth.message }
    });
    return;
  }

  const privateKey = process.env.MODEL_LICENSE_PRIVATE_KEY;
  if (!privateKey) {
    sendJson(response, 503, {
      error: { code: "MODEL_LICENSE_NOT_CONFIGURED", message: "Model access licensing is not configured." }
    });
    return;
  }

  try {
    const result = await supabaseAdminRPC("get_model_license_claims", {
      actor_id: auth.user.id
    });
    if (!result.ok || !result.data) {
      sendJson(response, 503, {
        error: { code: "MODEL_LICENSE_UNAVAILABLE", message: "Model access could not be refreshed." }
      });
      return;
    }

    const license = createSignedModelLicense({
      userId: auth.user.id,
      claims: result.data,
      privateKey
    });
    sendJson(response, 200, {
      license: license.token,
      issued_at: license.payload.issued_at,
      expires_at: license.payload.expires_at,
      allowed_model_ids: license.payload.allowed_model_ids
    });
  } catch {
    sendJson(response, 503, {
      error: { code: "MODEL_LICENSE_UNAVAILABLE", message: "Model access could not be refreshed." }
    });
  }
};
