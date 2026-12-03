"use strict";

const { sendJson, requireMethod } = require("../../../lib/http");
const { authenticateRequest } = require("../../../lib/supabase-auth");
const { supabaseAdminRPC } = require("../../../lib/supabase-rest");
const { signR2GetObject } = require("../../../lib/r2-presign");

module.exports = async function downloadModel(request, response) {
  if (!requireMethod(request, response, "POST")) return;

  const auth = await authenticateRequest(request);
  if (!auth.ok) {
    sendJson(response, auth.status, {
      error: { code: auth.code, message: auth.message }
    });
    return;
  }

  const modelId = request.body?.model_id;
  if (typeof modelId !== "string" || !/^[a-z0-9][a-z0-9_-]{1,63}$/.test(modelId)) {
    sendJson(response, 400, {
      error: { code: "INVALID_MODEL_ID", message: "A valid model ID is required." }
    });
    return;
  }

  try {
    const result = await supabaseAdminRPC("authorize_model_download", {
      actor_id: auth.user.id,
      requested_model_id: modelId
    });
    if (!result.ok) {
      const denied = result.status === 401 || result.status === 403;
      const unavailable = result.status === 404;
      sendJson(response, denied ? 403 : unavailable ? 409 : 503, {
        error: {
          code: denied ? "MODEL_ACCESS_DENIED" : unavailable ? "MODEL_NOT_AVAILABLE" : "MODEL_AUTHORIZATION_UNAVAILABLE",
          message: denied
            ? "Your account is not permitted to download this model."
            : unavailable
              ? "This model has not been uploaded or enabled yet."
              : "Model download authorization is temporarily unavailable."
        }
      });
      return;
    }

    const model = result.data;
    const supportedRuntimeArtifacts = new Set([
      "onnxruntime:onnx",
      "onnxruntime:ort",
      "coreml:mlmodel"
    ]);
    if (!model || !supportedRuntimeArtifacts.has(`${model.runtime_engine}:${model.format}`)) {
      sendJson(response, 409, {
        error: { code: "MODEL_RUNTIME_UNSUPPORTED", message: "This model format is not supported by the installed VANTA runtime." }
      });
      return;
    }
    if (typeof model.storage_key !== "string" || typeof model.file_name !== "string") {
      sendJson(response, 409, {
        error: { code: "MODEL_NOT_AVAILABLE", message: "This model has not been uploaded yet." }
      });
      return;
    }

    const configuredBucket = process.env.R2_BUCKET;
    if (!configuredBucket || model.storage_bucket !== configuredBucket) {
      throw new Error("R2_BUCKET_MISMATCH");
    }
    const signed = signR2GetObject(model.storage_key, {
      bucket: configuredBucket,
      expiresIn: 300
    });
    sendJson(response, 200, {
      model: {
        id: model.id,
        file_name: model.file_name,
        version: model.version,
        size_bytes: model.size_bytes,
        sha256: model.sha256,
        format: model.format,
        source_format: model.source_format,
        precision: model.precision,
        runtime_engine: model.runtime_engine
      },
      download_url: signed.url,
      expires_at: signed.expiresAt
    });
  } catch (error) {
    const code = ["R2_NOT_CONFIGURED", "R2_BUCKET_MISMATCH"].includes(error?.message) ? "MODEL_STORAGE_NOT_CONFIGURED" : "MODEL_DOWNLOAD_UNAVAILABLE";
    sendJson(response, 503, {
      error: { code, message: "Model downloads are temporarily unavailable." }
    });
  }
};
