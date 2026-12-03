"use strict";

const SUPPORTED_RUNTIME_ARTIFACTS = new Set([
  "onnxruntime:onnx",
  "onnxruntime:ort",
  "coreml:mlmodel"
]);

const { requireMethod, sendJson } = require("../../lib/http");
const { authenticateRequest } = require("../../lib/supabase-auth");
const { supabaseAdminRequest } = require("../../lib/supabase-rest");

module.exports = async function models(request, response) {
  if (!requireMethod(request, response, "GET")) return;

  const auth = await authenticateRequest(request);
  if (!auth.ok) {
    sendJson(response, auth.status, {
      error: { code: auth.code, message: auth.message }
    });
    return;
  }

  const result = await supabaseAdminRequest("ai_models", {
    select: "id,display_name,feature,file_name,format,source_format,precision,scale_factor,version,size_bytes,sha256,is_available,requires_pro,access_tier,runtime_engine",
    order: "feature.asc"
  });

  if (!result.ok) {
    sendJson(response, 503, {
      error: { code: "MODEL_CATALOG_UNAVAILABLE", message: "The model catalogue is temporarily unavailable." }
    });
    return;
  }

  sendJson(response, 200, {
    models: result.data.map(model => ({
      ...model,
      requires_login: true,
      download_available: model.is_available === true && SUPPORTED_RUNTIME_ARTIFACTS.has(`${model.runtime_engine}:${model.format}`)
    }))
  });
};
