import assert from "node:assert/strict";
import test from "node:test";
import { canManagePerformer } from "../lib/dashboard-role.ts";
import { prepareWork, validId, maxImage } from "../app/dashboard/portofolio/portfolio.ts";
import { gallery, eventDate } from "../app/dashboard/portofolio/gallery.ts";

test("only performers with both permissions can manage a portfolio", () => {
  const permissions = ["view_dashboard", "manage_own_profile"];
  for (const sub_role of ["mc", "singer", "musician", "tukang_kendang", "talent", "voice_over", "model", "aktor", "penari"]) {
    const account = { role: "creator", sub_role, permissions };
    assert.equal(canManagePerformer(account), true);
    for (const permission of permissions) {
      assert.equal(canManagePerformer({ ...account, permissions: [permission] }), false);
    }
    assert.equal(canManagePerformer({ ...account, role: "user" }), false);
  }
  assert.equal(canManagePerformer({ role: "creator", sub_role: "editor", permissions }), false);
});

test("gallery combines search, category and cover and preserves active filters across pages", () => {
  const works = Array.from({ length: 8 }, (_,i) => ({
    id: crypto.randomUUID(), title: String(i), category: "A & B", location: "Solo", image_url: i ? "/image" : null,
  }));
  const view = gallery(works, { q: " SOLO ", category: "A & B", cover: "with", page: "99" });
  assert.equal(view.photos, 7);
  assert.equal(view.page, 2);
  assert.deepEqual(view.items, [works[7]]);
  assert.equal(view.suffix(6), "?q=SOLO&category=A+%26+B&cover=with&page=2");
  assert.equal(view.suffix(5), "?q=SOLO&category=A+%26+B&cover=with");
  assert.deepEqual(gallery(works, { cover: "without" }).items, [works[0]]);
  assert.deepEqual(gallery(works, { category: "other" }).items, []);
  assert.equal(gallery([], { q: ["a","b"], page: "-1" }).page, 1);
});

test("event sort keeps undated works last without changing portfolio order", () => {
  const works = [{title:"B"}, {title:"A", event_date:"2024-02-29"}, {title:"C", event_date:"2025-01-01"}];
  assert.deepEqual(gallery(works, { sort:"recent" }).items.map(w => w.title), ["C","A","B"]);
  assert.deepEqual(gallery(works, { sort:"title" }).items.map(w => w.title), ["A","B","C"]);
  assert.equal(works[0].title, "B");
  assert.equal(eventDate("invalid"), "");
  assert.match(eventDate("2024-02-29"), /29.*2024/);
});

test("detaching a cover clears only the image reference and ignores arbitrary URLs", async () => {
  const input = new FormData();
  input.set("title", "Test");
  input.set("remove_cover", "yes");
  input.set("image_url", "https://example.org/");
  const body = await prepareWork(input);
  assert.equal(body.get("image_url"), "");
  assert.equal(body.has("remove_cover"), false);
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
