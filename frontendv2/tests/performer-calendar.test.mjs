import assert from "node:assert/strict";
import test from "node:test";
import { knownStatus, monthOf, parseSchedule, todayWib, validDate } from "../app/dashboard/kalender/calendar.ts";

test("calendar follows WIB at midnight even across years", () => {
  assert.equal(todayWib(new Date("2026-12-31T16:59:59Z")), "2026-12-31");
  assert.equal(todayWib(new Date("2026-12-31T17:00:00Z")), "2027-01-01");
});

test("calendar uses Monday first and whole months", () => {
  const feb = monthOf("2024-02-12");
  assert.equal(feb.offset, 3);
  assert.equal(feb.days.length, 29);
  assert.equal(feb.end, "2024-02-29");
  assert.equal(monthOf("2024-01-01").previous, "2023-12-01");
  assert.equal(monthOf("2024-12-31").next, "2025-01-01");
  assert.equal(monthOf("2024-01-01").offset, 0);
});

test("reject malformed dates and unexpected statuses", () => {
  for (const value of ["2025-02-29", "2025-13-01", "2026-04-31", "../profile", ["2026-01-01"], null])
    assert.equal(validDate(value), false);
  assert.equal(validDate("2024-02-29"), true);
  assert.equal(knownStatus("Unavailable"), true);
  assert.equal(knownStatus("constructor"), false);
});

const today = "2026-01-01";
function parse(mode, capacity, notes = "", date = today) {
  const form = new FormData();
  for (const [name, value] of Object.entries({ mode, capacity, notes, creator_id: "other" })) form.set(name, value);
  return parseSchedule(date, form, today);
}

test("only send allowed schedule fields and ignore hidden capacity", () => {
  assert.deepEqual(parse("closed", "9"), { date: today, is_unavailable: true, max_capacity: null, notes: null });
  assert.deepEqual(parse("default", "9", " test "), { date: today, is_unavailable: false, max_capacity: null, notes: "test" });
  assert.equal(parse("custom", "10000").max_capacity, 10000);
  assert.equal(parse("custom", "1").max_capacity, 1);
});

test("reject past dates, invalid modes, excessive notes and invalid capacity", () => {
  assert.equal(typeof parse("closed", "", "", "2025-12-31"), "string");
  assert.equal(typeof parse("unknown", "1"), "string");
  assert.equal(typeof parse("default", "", "x".repeat(501)), "string");
  for (const n of ["", "0", "-1", "1.5", "3e2", "10001"]) assert.equal(typeof parse("custom", n), "string");
});
