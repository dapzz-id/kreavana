import assert from "node:assert/strict";
import test from "node:test";
import { amount, money, validAccount, validPin } from "../app/dashboard/dompet/model.ts";

test("rupiah amount is an integer within the request bounds", () => {
  assert.equal(amount("10000"), 10000);
  assert.equal(amount("9999999999999"), 9999999999999);
  for (const value of ["9999", "10000.50", "1e5", "-10000", "10000000000000", "", null])
    assert.equal(amount(value), null);
});

test("account and PIN preserve leading zeroes and reject nonnumeric data", () => {
  assert.ok(validAccount("00123456789"));
  assert.ok(!validAccount("12345"));
  assert.ok(!validAccount("1234-5678"));
  assert.ok(validPin("001234", true));
  assert.ok(validPin("0001"));
  assert.ok(!validPin("0001", true));
  assert.ok(!validPin("123456789"));
  assert.ok(!validPin("1234a"));
});

test("missing or invalid amounts never appear as a real balance", () => {
  for (const value of [undefined, null, "", "invalid"]) assert.equal(money(value), "—");
  assert.match(money("12345.50"), /12\.345,5/);
  assert.match(money(0), /Rp.*0/);
});
