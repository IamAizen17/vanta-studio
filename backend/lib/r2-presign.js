"use strict";

const { createHmac } = require("node:crypto");

function awsEncode(value) {
  return encodeURIComponent(value).replace(/[!'()*]/g, character =>
    "%" + character.charCodeAt(0).toString(16).toUpperCase()
  );
}

function hmac(key, value, encoding) {
  return createHmac("sha256", key).update(value, "utf8").digest(encoding);
}

function signR2GetObject(objectKey, {
  accountId = process.env.R2_ACCOUNT_ID,
  bucket = process.env.R2_BUCKET,
  accessKeyId = process.env.R2_ACCESS_KEY_ID,
  secretAccessKey = process.env.R2_SECRET_ACCESS_KEY,
  expiresIn = 300,
  now = new Date()
} = {}) {
  if (![accountId, bucket, accessKeyId, secretAccessKey].every(value =>
    typeof value === "string" && value.length > 0
  )) {
    throw new Error("R2_NOT_CONFIGURED");
  }
  if (typeof objectKey !== "string" || !objectKey || objectKey.startsWith("/") ||
      objectKey.split("/").some(part => !part || part === "." || part === "..")) {
    throw new Error("INVALID_OBJECT_KEY");
  }
  if (!Number.isInteger(expiresIn) || expiresIn < 1 || expiresIn > 604800) {
    throw new Error("INVALID_EXPIRATION");
  }

  const date = now.toISOString().replace(/[:-]|\.\d{3}/g, "");
  const shortDate = date.slice(0, 8);
  const region = "auto";
  const service = "s3";
  const host = `${accountId}.r2.cloudflarestorage.com`;
  const canonicalUri = `/${awsEncode(bucket)}/${objectKey.split("/").map(awsEncode).join("/")}`;
  const scope = `${shortDate}/${region}/${service}/aws4_request`;
  const query = {
    "X-Amz-Algorithm": "AWS4-HMAC-SHA256",
    "X-Amz-Credential": `${accessKeyId}/${scope}`,
    "X-Amz-Date": date,
    "X-Amz-Expires": String(expiresIn),
    "X-Amz-SignedHeaders": "host"
  };
  const canonicalQuery = Object.entries(query)
    .sort(([a], [b]) => a.localeCompare(b))
    .map(([key, value]) => `${awsEncode(key)}=${awsEncode(value)}`)
    .join("&");
  const canonicalRequest = [
    "GET",
    canonicalUri,
    canonicalQuery,
    `host:${host}\n`,
    "host",
    "UNSIGNED-PAYLOAD"
  ].join("\n");
  const stringToSign = [
    "AWS4-HMAC-SHA256",
    date,
    scope,
    createHmac("sha256", "AWS4" + secretAccessKey)
      .update(canonicalRequest, "utf8")
      .digest("hex")
  ].join("\n");
  const dateKey = hmac("AWS4" + secretAccessKey, shortDate);
  const regionKey = hmac(dateKey, region);
  const serviceKey = hmac(regionKey, service);
  const signingKey = hmac(serviceKey, "aws4_request");
  const signature = hmac(signingKey, stringToSign, "hex");
  const url = new URL(`https://${host}${canonicalUri}`);
  for (const [key, value] of Object.entries(query)) url.searchParams.set(key, value);
  url.searchParams.set("X-Amz-Signature", signature);

  return {
    url: url.toString(),
    expiresAt: new Date(now.getTime() + expiresIn * 1000).toISOString()
  };
}

module.exports = { signR2GetObject };
