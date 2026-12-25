import test from "node:test";
import assert from "node:assert/strict";
import { choices, command, day, matches, owns, validId } from "../app/dashboard/booking/model.ts";

const owner = "019d734a-1106-7b29-a119-121212121212";
const client = "019d734a-1106-7b29-a119-131313131313";
const draft = {
  id: "019d734a-1106-7b29-a119-141414141414", creator_id: owner, client_id: client,
  contract_status: "draft", work_status: "scheduled", creator_approved: false,
};
test("performer must own the creator side of the contract", () => {
  assert.ok(owns(draft, owner));
  assert.ok(!owns(draft, client));
  assert.ok(!owns({ ...draft, client_id: owner }, owner));
  assert.ok(!validId("../profile"));
  assert.ok(!validId([draft.id]));
});

test("approval cannot be repeated and starting work needs an agreed booking", () => {
  assert.equal(command(draft, "approve").body.transition, "approve");
  assert.equal(command({ ...draft, creator_approved: true }, "approve"), null);
  assert.equal(command(draft, "start"), null);
  const active = { ...draft, contract_status: "approved" };
  assert.equal(command(active, "start").path, "confirm-schedule");
  assert.equal(command(active, "submit_work"), null);
  for (const work_status of ["revision", "in_progress"]) {
    const work = { ...active, work_status };
    assert.equal(command(work, "start"), null);
    assert.deepEqual(command(work, "submit_work", "ignored").body, { transition: "submit_work" });
  }
});

test("terminal, unknown and disputed contracts are locked", () => {
  for (const contract_status of ["cancelled", "disputed", "completed", "unknown"])
    assert.deepEqual(choices({ ...draft, contract_status }), []);
  assert.deepEqual(choices({ ...draft, contract_status: "active", work_status: "done" }), []);
  assert.equal(command(draft, "pay_escrow"), null);
  assert.equal(command(draft, "approve_work"), null);
});

test("cancellation requires a bounded reason and separate confirmation", () => {
  for (const value of [" ", "x".repeat(1001), {}, null])
    assert.equal(command(draft, "request_cancellation", value), null);
  assert.deepEqual(command(draft, "request_cancellation", " alasan ").body.metadata, { reason: "alasan" });
  assert.equal(command(draft, "confirm_cancellation"), null);
  assert.deepEqual(choices({ ...draft, contract_status: "cancel_requested" }), ["confirm_cancellation"]);
});

test("filter dates include both WIB endpoints and search respects status", () => {
  const row = { ...draft, title: "MC", client: { name: "Klien" },
    scheduled_start_date: "2026-12-31T17:00:00.000000Z", scheduled_end_date: "2027-01-02" };
  assert.equal(day(row.scheduled_start_date), "2027-01-01");
  assert.ok(matches(row, "masuk", "mc", "2027-01-01"));
  assert.ok(matches(row, "semua", "klien", "2027-01-02"));
  assert.ok(!matches(row, "aktif", "", ""));
  assert.ok(!matches(row, "semua", "", "2026-12-31"));
});
