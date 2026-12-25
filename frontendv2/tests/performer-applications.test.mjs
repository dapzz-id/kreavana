import test from "node:test";
import assert from "node:assert/strict";
import { canApply, performerRole } from "../lib/dashboard-role.ts";
import { belongs, incoming, openFor, positions, proposal, reply, status } from "../app/dashboard/lamaran/model.ts";

const permissions = ["view_dashboard", "view_opportunities", "manage_own_profile"];
const account = { role: "creator", sub_role: "mc", permissions };
function form(fields) {
  const data = new FormData();
  for (const [key, value] of Object.entries(fields)) data.set(key, value);
  return data;
}

test("only performers with all required permissions can apply", () => {
  for (const sub_role of ["mc", "singer", "musician", "tukang_kendang", "talent", "model", "aktor", "penari", "voice over"])
    assert.ok(canApply({ ...account, sub_role }));
  for (const missing of permissions)
    assert.ok(!canApply({ ...account, permissions: permissions.filter(p => p !== missing) }));
  assert.ok(!canApply({ ...account, role: "user" }));
  assert.ok(!canApply({ ...account, sub_role: "editor" }));
});

test("only matching positions from the actual requirements are offered", () => {
  const role = performerRole({ ...account, sub_role: "musician" });
  assert.deepEqual(positions({ requirements: [{ sub_role_slug: "tukang_kendang" }, { sub_role_slug: "mc" }] }, role.slugs), ["tukang_kendang"]);
  assert.deepEqual(positions({ sub_role_slug: "musisi" }, role.slugs), ["musisi"]);
});

test("project owner, closed, expired and started projects are excluded", () => {
  const p = { type: "project", posted_by: "client", event_progress: 0, status: "open", deadline: "2027-02-20" };
  assert.ok(openFor(p, "owner", p.deadline));
  assert.ok(!openFor(p, "client", p.deadline));
  assert.ok(!openFor(p, "owner", "2027-02-21"));
  for (const extra of [{ status: "closed" }, { event_progress: 1 }, { type: "location" }, { event_date: "2027-02-19" }])
    assert.ok(!openFor({ ...p, ...extra }, "owner", p.deadline));
});

test("proposal validates fees, role, pitch, notes and omits extra fields", () => {
  const input = { role: "mc", price: "200000", pitch: " Pesan lamaran ", notes: "", creator_id: "other" };
  assert.deepEqual(proposal(form(input), ["mc"]), {
    sub_role_slug: "mc", pitch_message: "Pesan lamaran", questions_notes: null, bid_price: 200000,
  });
  for (const price of ["", "0", "-1", "1e7", "1.2", "10000000000000"])
    assert.equal(proposal(form({ ...input, price }), ["mc"]), null);
  for (const fields of [{ role: "admin" }, { pitch: "singkat" }, { pitch: "a".repeat(2001) }, { notes: "a".repeat(1001) }])
    assert.equal(proposal(form({ ...input, ...fields }), ["mc"]), null);
});

const offer = { status: "under_consideration", counter_offer_status: "pending", counter_offer_by: "client",
  counter_offer_price: 150000, creator_id: "owner", opportunity_id: "project" };
const response = { action: "accept", expected: "150000", previousNotes: "" };
test("ownership, direction and changed offer checks", () => {
  assert.ok(belongs(offer, "owner", "project"));
  assert.ok(!belongs(offer, "other", "project"));
  assert.ok(!belongs(offer, "owner", "other"));
  assert.ok(incoming(offer));
  assert.equal(status({ ...offer, counter_offer_by: "creator" }), "Menunggu klien");
  for (const change of [{ counter_offer_price: 5 }, { counter_offer_notes: "baru" }, { counter_offer_by: "creator" },
    { counter_offer_status: "accepted" }, { status: "approved" }, { status: "rejected" }])
    assert.equal(reply({ ...offer, ...change }, form(response)), null);
});

test("allow only the three supported responses and validate counter amount", () => {
  for (const action of ["accept", "decline"])
    assert.deepEqual(reply(offer, form({ ...response, action, price: "1" })), { action });
  assert.equal(reply(offer, form({ ...response, action: "approve" })), null);
  const bid = { ...response, action: "counter", notes: " Catatan ", price: "180000" };
  assert.deepEqual(reply(offer, form(bid)), { action: "counter", counter_offer_price: 180000, counter_offer_notes: "Catatan" });
  assert.equal(reply(offer, form({ ...bid, price: "0" })), null);
});
