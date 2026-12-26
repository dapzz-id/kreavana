import test from "node:test";
import assert from "node:assert/strict";
import { summarize, pair, canRate, canDispute, ratingPayload, appealPayload } from "../app/dashboard/ulasan/model.ts";
import { canApply } from "../lib/dashboard-role.ts";

const account = { role: "creator", permissions: ["view_dashboard", "manage_own_profile", "view_opportunities"] };
test("review access uses performer role and permissions", () => {
  for (const sub_role of ["mc", "singer", "musician", "tukang_kendang", "talent", "model", "aktor", "penari", "voice over"])
    assert.ok(canApply({ ...account, sub_role }));
  assert.ok(!canApply({ ...account, sub_role: "editor" }));
  assert.ok(!canApply({ ...account, sub_role: "mc", permissions: [] }));
});

test("ratings use half-star thresholds, only explicit time assessments count", () => {
  const stats = summarize([
    { source: "opportunity", rating: 4.5, is_on_time: true },
    { source: "opportunity", rating: 3.5, is_on_time: false },
    { source: "opportunity", rating: 2.49, is_on_time: null },
    { source: "marketplace", rating: 5, is_on_time: true },
  ]);
  assert.deepEqual(stats.stars, [0, 1, 0, 1, 2]);
  assert.equal(stats.onTime, 50);
  assert.equal(stats.eligible, 2);
  assert.equal(stats.marketplace, 1);
  assert.equal(stats.projects, 3);
  assert.equal(summarize([]).average, null);
  assert.equal(summarize([{ source: "marketplace", rating: 5 }]).onTime, null);
});

const received = { opportunity_id: "p", reviewer_id: "client", creator_id: "me" };
const sent = { opportunity_id: "p", reviewer_id: "me", creator_id: "client" };
test("exclude other project participants and removed reviews", () => {
  const result = pair([{ ...received, creator_id: "other" }, { ...received, dispute_status: "removed" },
    { ...sent, opportunity_id: "elsewhere" }, { ...sent, creator_id: "other" }, received, sent], "p", "me", "client");
  assert.equal(result.received, received);
  assert.equal(result.sent, sent);
});

test("only approved performers can rate once after closure", () => {
  for (const status of ["closed", "completed"]) {
    assert.ok(canRate(status, true));
    assert.ok(!canRate(status, true, sent));
    assert.ok(!canRate(status, false));
  }
  assert.ok(!canRate("open", true));
  assert.ok(!canDispute(undefined));
  for (const dispute_status of ["pending", "removed", "unknown"]) assert.ok(!canDispute({ ...received, dispute_status }));
  assert.ok(canDispute({ ...received, dispute_status: "none" }));
});

test("server chooses the recipient and only accepts one to five stars", () => {
  const form = new FormData();
  form.set("creator_id", "other");
  form.set("comment", " Pesan ");
  form.set("rating", "4");
  assert.deepEqual(ratingPayload(form, "client"), { creator_id: "client", rating: 4, comment: "Pesan" });
  for (const invalid of ["", "-1", "0", "6", "2e0", "4.5"]) {
    form.set("rating", invalid);
    assert.equal(ratingPayload(form, "client"), null);
  }
});

test("appeal requires a reason and accepts only optional HTTPS evidence without credentials", () => {
  const form = new FormData();
  form.set("reason", "singkat");
  form.set("evidence", "");
  assert.equal(appealPayload(form), null);
  form.set("reason", "Keterangan banding");
  assert.deepEqual(appealPayload(form), { reason: "Keterangan banding" });
  for (const url of ["javascript:alert(1)", "http://example.org", "https://name@example.org/", "//host"]) {
    form.set("evidence", url);
    assert.equal(appealPayload(form), null);
  }
  form.set("evidence", "https://example.org/file");
  assert.equal(appealPayload(form).evidence_url, "https://example.org/file");
});
