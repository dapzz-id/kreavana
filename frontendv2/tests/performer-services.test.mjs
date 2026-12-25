import test from "node:test";
import assert from "node:assert/strict";
import { performerRole } from "../lib/dashboard-role.ts";
import { ownsPackage, packageFields, profileChanges } from "../app/dashboard/_professional/model.ts";

test("performer types follow the service keys and enforce ownership", () => {
  for (const [sub_role, type] of Object.entries({
    mc: "mc_tarif", singer: "singer_tarif", musician: "musik_paket", tukang_kendang: "musik_paket",
    talent: "talent_tarif", actor: "talent_tarif", dancer: "talent_tarif", voice_over: "talent_tarif", model: "talent_tarif",
  })) {
    assert.equal(performerRole({role:"creator", sub_role}).packageType, type);
    const item = {creator_id: "a", category: "creator_package", package_type: type};
    assert.ok(ownsPackage(item, "a", type));
    assert.ok(!ownsPackage(item, "b", type));
    assert.ok(!ownsPackage({...item, category: "eo_event_package"}, "a", type));
    assert.ok(!ownsPackage({...item, package_type: "foto_paket"}, "a", type));
    assert.equal(ownsPackage({...item, package_type: "talent_profil"}, "a", type), type === "talent_tarif");
  }
});

test("package forms whitelist fields, preserve price precision and reject invalid rupiah", () => {
  const data = new FormData();
  data.set("title", "Test");
  data.set("duration_info", "1 jam");
  data.set("description", "");
  data.set("package_type", "eo_paket");
  data.set("status", "active");
  data.set("price", "9999999999999");
  const body = packageFields(data, "mc_tarif");
  assert.equal(body.get("price"), "9999999999999");
  assert.equal(body.get("package_type"), "mc_tarif");
  assert.equal(body.get("status"), null);
  for (const price of ["", "-1", "10.99", "1e6", "10000000000000", "NaN"]) {
    data.set("price", price);
    assert.equal(typeof packageFields(data, "mc_tarif"), "string");
  }
});

test("capacity-only edits omit IAM identity fields, account roles and client-provided URLs", () => {
  const current = {name:"Test", username:"test", max_work_capacity: 2};
  const data = new FormData();
  data.set("name", current.name);
  data.set("username", current.username);
  data.set("capacity", "0");
  data.set("sub_role", "mc");
  data.set("avatar_url", "https://example.org");
  assert.deepEqual(profileChanges(data,current), {max_work_capacity:0});
  data.set("capacity", "");
  assert.deepEqual(profileChanges(data,current), {max_work_capacity:null});
  data.set("capacity", "10001");
  assert.equal(typeof profileChanges(data,current), "string");
});
