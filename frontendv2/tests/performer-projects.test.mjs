import test from "node:test";
import assert from "node:assert/strict";
import { active, delivery, maxSize, permitted, progress, safeUrl } from "../app/dashboard/proyek/model.ts";

const c = { contract_status: "active", work_status: "in_progress", creator_id: "me", opportunity_id: "project" };
const a = { creator_id: "me", opportunity_id: "project", status: "approved", worker_status: "in_progress", worker_progress: 20 };

test("only the assigned approved performer can update this project", () => {
  assert.ok(permitted(c, a, "progres"));
  assert.ok(permitted(c, a, "kirim"));
  for (const fields of [{ creator_id: "other" }, { opportunity_id: "other" }, { status: "pending" }, { worker_progress: 100 }])
    assert.ok(!permitted(c, { ...a, ...fields }, "kirim"));
  assert.ok(!permitted(c, undefined, "progres"));
  assert.ok(!permitted(c, a, "approve"));
});

test("no updates to inactive, scheduled or closed contracts", () => {
  for (const contract_status of ["disputed", "cancelled", "completed", "cancel_requested", "draft"])
    assert.ok(!active({ ...c, contract_status }));
  for (const work_status of ["scheduled", "completed", "cancelled", "unknown"])
    assert.ok(!permitted({ ...c, work_status }, a, "kirim"));
  assert.ok(!permitted({ ...c, work_status: "review" }, a, "progres"));
  assert.ok(permitted({ ...c, work_status: "review" }, a, "kirim"));
  assert.ok(permitted({ ...c, work_status: "revision" }, a, "kirim"));
});

test("cannot mark a project completed through progress", () => {
  for (const value of ["100", "101", "1.2", "1e1", "-1", "", null]) assert.equal(progress(value), null);
  assert.equal(progress("0"), 0);
  assert.equal(progress("99"), 99);
});

function form() {
  const body = new FormData();
  body.set("title", " Hasil baru ");
  body.set("notes", "");
  body.set("creator_id", "other");
  return body;
}
test("only allow HTTPS links without credentials and strip extra fields", async () => {
  for (const url of ["javascript:alert(1)", "http://example.org", "https://me@host/", "//host", ""])
    assert.equal(safeUrl(url), null);
  const input = form();
  input.set("url", "https://example.org/demo");
  assert.deepEqual(Object.fromEntries(await delivery(input)), { title: "Hasil baru", type: "link", url: "https://example.org/demo" });
});

test("reject mismatched and oversized files, normalize filename and reject mixed input", async () => {
  const input = form();
  input.set("file", new File(["bad"], "audio.mp3"));
  assert.equal(await delivery(input), null);
  input.set("file", new File([new Uint8Array(maxSize + 1)], "large.pdf"));
  assert.equal(await delivery(input), null);
  input.set("file", new File(["RIFF1234WAVE"], "music.wav"));
  const payload = await delivery(input);
  assert.equal(payload.get("file").name, "hasil.wav");
  assert.equal(payload.get("type"), "document");
  input.set("url", "https://example.org/demo");
  assert.equal(await delivery(input), null);
});
