import test from "node:test";
import assert from "node:assert/strict";
import { clean, destination, historyRows, paginate, validEnvelope } from "../app/dashboard/chat/model.ts";
import { createIdentity, display, seal } from "../app/dashboard/chat/device.ts";

test("chat content is bounded and trimmed", () => {
  assert.equal(clean(" Halo 👋 "), "Halo 👋");
  for (const input of [" ", null, 42, "a\0b", "a".repeat(2001)]) assert.equal(clean(input), "");
});

test("pagination handles filtered results and deletion of the last item on a page", () => {
  assert.deepEqual(paginate([1,2,3], "2", 2).items, [3]);
  assert.equal(paginate([1,2], "2", 2).page, 1);
  assert.deepEqual(historyRows({ 0: "new", 2: "old" }), ["new", "old"]);
  assert.equal(historyRows({ error: "No access" }), null);
  assert.equal(historyRows(null), null);
});

test("notification links only use allowed internal routes with appropriate permissions", () => {
  const id = "019d734a-1106-7b29-a119-141414141414";
  const item = { type: "message", data: { chat_id: id, url: "https://example.org" } };
  assert.equal(destination(item, true, false, false), "/dashboard/chat/" + id);
  assert.equal(destination(item, false, true, true), null);
  assert.equal(destination({ type: "contract", data: { contract_id: "../admin" } }, true, true, true), null);
  assert.equal(destination({ type: "wallet" }, false, false, false), null);
  assert.equal(destination({ type: "review" }, true, true, true), "/dashboard/ulasan");
});

test("browser devices exchange Unicode text without exporting private keys", async () => {
  const sender = await createIdentity();
  const recipient = await createIdentity();
  const devices = [sender, recipient];
  assert.equal(sender.privateKey.extractable, false);
  const text = "Jadwal latihan 🎹";
  const payload = await seal(text, devices);
  assert.ok(validEnvelope(payload, devices));
  assert.equal(validEnvelope({ ...payload, message_keys: payload.message_keys.slice(1) }, devices), false);
  assert.equal(JSON.stringify(payload).includes(text), false);
  for (const device of devices) {
    const key = payload.message_keys.find(row => row.device_id === device.id).encrypted_key;
    const message = { ...payload, key, encryption_version: 1 };
    assert.equal(await display(message, device), text);
    assert.match(await display(message), /terenkripsi/);
  }
  assert.equal(await display({ encryption_version: 0, text }), text);
});
