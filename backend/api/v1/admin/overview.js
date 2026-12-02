"use strict";

const { requireMethod, sendJson } = require("../../../lib/http");
const { authenticateRequest } = require("../../../lib/supabase-auth");
const { supabaseAdminRequest } = require("../../../lib/supabase-rest");

module.exports = async function adminOverview(request, response) {
  if (!requireMethod(request, response, "GET")) return;

  const auth = await authenticateRequest(request);
  if (!auth.ok) {
    sendJson(response, auth.status, {
      error: { code: auth.code, message: auth.message }
    });
    return;
  }

  const profile = await supabaseAdminRequest("profiles", {
    select: "role",
    id: `eq.${auth.user.id}`,
    limit: "1"
  });

  if (!profile.ok) {
    sendJson(response, 503, {
      error: { code: "ADMIN_CHECK_UNAVAILABLE", message: "Administrator access could not be verified." }
    });
    return;
  }

  if (profile.data[0]?.role !== "admin") {
    sendJson(response, 403, {
      error: { code: "FORBIDDEN", message: "Administrator access is required." }
    });
    return;
  }

  const [profiles, subscriptions, events] = await Promise.all([
    supabaseAdminRequest("profiles", { select: "id", limit: "1" }, "HEAD"),
    supabaseAdminRequest("subscriptions", { select: "id,plan,status", limit: "1000" }),
    supabaseAdminRequest("usage_events", { select: "id,event_type,created_at", created_at: `gte.${new Date(Date.now() - 30 * 86400000).toISOString()}`, limit: "1000" })
  ]);

  if (!profiles.ok || !subscriptions.ok || !events.ok) {
    sendJson(response, 503, {
      error: { code: "ANALYTICS_UNAVAILABLE", message: "Administrator analytics are temporarily unavailable." }
    });
    return;
  }

  const totalUsers = Number(profiles.count || 0);
  const activeSubscriptions = subscriptions.data.filter(row => row.status === "active" || row.status === "trialing").length;
  const planCounts = subscriptions.data.reduce((counts, row) => {
    counts[row.plan] = (counts[row.plan] || 0) + 1;
    return counts;
  }, {});
  const eventCounts = events.data.reduce((counts, row) => {
    counts[row.event_type] = (counts[row.event_type] || 0) + 1;
    return counts;
  }, {});

  sendJson(response, 200, {
    generated_at: new Date().toISOString(),
    period_days: 30,
    users: { total: totalUsers },
    subscriptions: { active: activeSubscriptions, by_plan: planCounts },
    usage_events: { total: events.data.length, by_type: eventCounts },
    limitations: ["Usage event query is capped at 1000 rows."]
  });
};
