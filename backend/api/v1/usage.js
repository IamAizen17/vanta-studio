"use strict";

const { requireMethod, sendJson } = require("../../lib/http");
const { authenticateRequest } = require("../../lib/supabase-auth");
const { supabaseUserRequest } = require("../../lib/supabase-rest");

module.exports = async function usage(request, response) {
  if (!requireMethod(request, response, "GET")) return;

  const auth = await authenticateRequest(request);
  if (!auth.ok) {
    sendJson(response, auth.status, {
      error: { code: auth.code, message: auth.message }
    });
    return;
  }

  const [subscription, usage] = await Promise.all([
    supabaseUserRequest(auth.accessToken, "subscriptions", {
      select: "plan,status,current_period_end,cancel_at_period_end",
      user_id: `eq.${auth.user.id}`,
      limit: "1"
    }),
    supabaseUserRequest(auth.accessToken, "daily_usage", {
      select: "usage_date,local_import_bytes,cloud_exports,ai_jobs",
      user_id: `eq.${auth.user.id}`,
      usage_date: `eq.${new Date().toISOString().slice(0, 10)}`,
      limit: "1"
    })
  ]);

  if (!subscription.ok || !usage.ok) {
    sendJson(response, 503, {
      error: { code: "ACCOUNT_DATA_UNAVAILABLE", message: "Account usage is temporarily unavailable." }
    });
    return;
  }

  sendJson(response, 200, {
    subscription: subscription.data[0] || {
      plan: "free",
      status: "inactive",
      current_period_end: null,
      cancel_at_period_end: false
    },
    usage: usage.data[0] || {
      usage_date: new Date().toISOString().slice(0, 10),
      local_import_bytes: 0,
      cloud_exports: 0,
      ai_jobs: 0
    }
  });
};
