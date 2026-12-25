import assert from "node:assert/strict";
import test from "node:test";
import { canManagePerformerPortfolio } from "../lib/dashboard-role.ts";
import { prepareWork, validId, maxImage } from "../app/dashboard/portofolio/portfolio.ts";

test("only performers with both permissions can manage a portfolio", () => {
  const permissions = ["view_dashboard", "manage_own_profile"];
  for (const sub_role of ["mc", "singer", "musician", "tukang_kendang", "talent", "voice_over"]) {
    const account = { role: "creator", sub_role, permissions };
    assert.equal(canManagePerformerPortfolio(account), true);
    for (const permission of permissions) {
      assert.equal(canManagePerformerPortfolio({ ...account, permissions: [permission] }), false);
    }
    assert.equal(canManagePerformerPortfolio({ ...account, role: "user" }), false);
  }
  assert.equal(canManagePerformerPortfolio({ role: "creator", sub_role: "editor", permissions }), false);
});

test("only UUID item identifiers are accepted", () => {
  assert.ok(validId(crypto.randomUUID()));
  for (const id of ["", "reorder", "../profile", "12", crypto.randomUUID() + "?x=y"]) assert.ok(!validId(id));
});

test("only approved fields are forwarded and dates and file limits are checked", async () => {
  const data = new FormData();
  assert.equal(typeof await prepareWork(data), "string");
  data.set("title", " Test ");
  data.set("user_id", crypto.randomUUID());
  data.set("_method", "DELETE");
  data.set("image_url", "https://example.org/");
  data.set("event_date", "2024-02-29");
  const result = await prepareWork(data);
  assert.ok(result instanceof FormData);
  assert.equal(result.get("title"), "Test");
  assert.deepEqual([...result.keys()], ["title", "category", "location", "client_name", "description", "event_date"]);
  data.set("event_date", "2025-02-29");
  assert.equal(typeof await prepareWork(data), "string");
  data.delete("event_date");
  data.set("image", new File(["text"], "fake.png", {type: "image/png"}));
  assert.equal(typeof await prepareWork(data), "string");
  data.set("image", new File([new Uint8Array(maxImage+1)], "large.jpg", {type: "image/jpeg"}));
  assert.equal(typeof await prepareWork(data), "string");
});
