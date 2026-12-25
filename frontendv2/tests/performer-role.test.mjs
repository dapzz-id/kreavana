import assert from "node:assert/strict";
import test from "node:test";
import { performerRole, roleLabel } from "../lib/dashboard-role.ts";

test("performer accounts use their own opportunity filters", () => {
  for (const [sub_role, label] of [
    ["mc", "MC"], ["singer", "Penyanyi"], ["musician", "Musisi"],
    ["tukang_kendang", "Musisi"], ["talent", "Talent & Performer"],
    ["Model", "Talent & Performer"], ["Aktor", "Talent & Performer"],
    ["Penari", "Talent & Performer"], ["Voice Over", "Talent & Performer"],
  ]) {
    const account = { role: "creator", sub_role };
    assert.equal(roleLabel(account), label);
    assert.ok(performerRole(account).slugs.includes(sub_role.toLowerCase().replace(" ", "_")));
  }
  const musician = performerRole({ role: "creator", sub_role: "musician" });
  assert.ok(musician.slugs.includes("tukang_kendang"));
  assert.ok(!musician.slugs.includes("singer"));
});

test("other dashboards and unknown values do not select the performer workspace", () => {
  for (const role of ["user", "marketing", "admin", undefined]) {
    assert.equal(performerRole({ role, sub_role: "mc" }), undefined);
  }
  for (const sub_role of [null, "", "photographer", "talent_extra", "mc&limit=99"]) {
    assert.equal(performerRole({ role: "creator", sub_role }), undefined);
  }
});
