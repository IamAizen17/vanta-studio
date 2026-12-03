"use strict";

const crypto = require("node:crypto");

const OFFLINE_LEASE_SECONDS = 72 * 60 * 60;

function base64url(value) {
  return Buffer.from(value).toString("base64url");
}

function createSignedModelLicense({ userId, claims, privateKey, now = Date.now() }) {
  if (!userId || !claims || !privateKey) {
    throw new Error("MODEL_LICENSE_NOT_CONFIGURED");
  }

  const issuedAt = Math.floor(now / 1000);
  const leaseEnd = issuedAt + OFFLINE_LEASE_SECONDS;
  const proEnd = claims.pro_active && claims.pro_expires_at
    ? Math.floor(new Date(claims.pro_expires_at).getTime() / 1000)
    : null;
  const expiresAt = proEnd && proEnd < leaseEnd ? proEnd : leaseEnd;

  const allowed = new Set([
    ...(Array.isArray(claims.free_model_ids) ? claims.free_model_ids : []),
    ...(Array.isArray(claims.pro_model_ids) ? claims.pro_model_ids : []),
    ...(Array.isArray(claims.special_model_ids) ? claims.special_model_ids : []),
    ...(Array.isArray(claims.admin_model_ids) ? claims.admin_model_ids : [])
  ]);

  const payload = {
    version: 1,
    license_id: crypto.randomUUID(),
    subject: userId,
    role: claims.role === "admin" ? "admin" : "user",
    issued_at: issuedAt,
    expires_at: expiresAt,
    offline_lease_seconds: OFFLINE_LEASE_SECONDS,
    allowed_model_ids: [...allowed].sort()
  };
  const encodedPayload = base64url(JSON.stringify(payload));
  const signature = crypto.sign(
    null,
    Buffer.from(encodedPayload, "utf8"),
    privateKey
  );
  return {
    token: encodedPayload + "." + signature.toString("base64url"),
    payload
  };
}

module.exports = { createSignedModelLicense, OFFLINE_LEASE_SECONDS };
