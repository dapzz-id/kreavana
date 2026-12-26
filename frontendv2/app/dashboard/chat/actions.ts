"use server";

import { createPublicKey } from "node:crypto";
import { headers } from "next/headers";
import { revalidatePath } from "next/cache";
import { redirect } from "next/navigation";
import { validId } from "../booking/model";
import { alerts, chat, clean, paginate, validEnvelope, type Envelope } from "./model";
import { access, api, member, messages, notices, recipients } from "./server";

async function origin() {
  return !!(await headers()).get("origin");
}

export async function manage(action: string, id = "", message = "") {
  if (!await origin()) return false;
  const notification = action === "deleteAlert" || action === "readAlerts";
  const { owner } = await access(notification ? alerts : chat);
  let result;
  if (notification) {
    if (action === "readAlerts") result = await api("notifications/read", "PUT");
    else if (validId(id) && (await notices(owner))?.some(n => n.id === id))
      result = await api("notifications/" + id, "DELETE");
  } else if (action === "start" && validId(id) && id !== owner) {
    const data = (await api("chats/personal", "POST", { user_id: id }))?.data;
    if (validId(data?.id) && data.user_id === id) {
      revalidatePath(chat);
      redirect(chat + "/" + data.id);
    }
  } else if (action === "readAll") result = await api("chats/read-all", "POST");
  else if (validId(id)) {
    await member(id);
    if (action === "read") result = await api("chats/" + id + "/read", "POST");
    if (action === "hide" && validId(message) && (await messages(id))?.some(m => m.id === message))
      result = await api("chats/" + id + "/messages/" + message + "/delete", "POST", { scope: "me" });
  }
  if (result) revalidatePath(notification ? alerts : chat);
  return !!result;
}

export async function register(owner: string, device: string, spki: string) {
  if (!await origin() || !validId(device) || typeof spki !== "string" || spki.length > 1024) return false;
  if ((await access()).owner !== owner) return false;
  try {
    const key = createPublicKey({ key: Buffer.from(spki, "base64"), type: "spki", format: "der" });
    if (key.asymmetricKeyType !== "rsa" || key.asymmetricKeyDetails?.modulusLength !== 2048) return false;
    const public_key = key.export({ type: "pkcs1", format: "pem" });
    return !!await api("user/devices", "POST", { device_id: device, public_key });
  } catch { return false; }
}

export async function readThread(id: string, device: string, page: number) {
  const { room } = await member(id);
  const rows = await messages(id, validId(device) ? device : undefined);
  if (!rows) return null;
  const result = paginate(rows, page, 30);
  return { ...result, unread: room.unread_count };
}

export async function devicesFor(id: string) {
  const { room, owner } = await member(id);
  return recipients(room, owner);
}

export async function send(id: string, sender: string, reply: string, payload: Envelope | string) {
  if (!await origin()) return false;
  const { room, owner } = await member(id);
  if (sender !== owner) return false;
  const targets = await recipients(room, owner);
  if (!targets || (reply && (!validId(reply) || !(await messages(id))?.some(m => m.id === reply)))) return false;
  let body;
  if (typeof payload === "string") {
    if (!targets.noPeer || room.isGroup || !clean(payload)) return false;
    body = { message: clean(payload), encryption_version: 0 };
  } else {
    if (!targets.complete || !validEnvelope(payload, targets.devices)) return false;
    body = { ciphertext: payload.ciphertext, iv: payload.iv, encryption_version: 1,
      message_keys: payload.message_keys.map(({ device_id, encrypted_key }) => ({ device_id, encrypted_key })) };
  }
  const sent = await api("chats/" + id + "/messages", "POST", { ...body, type: "text", reply_to_id: reply || null });
  if (sent) revalidatePath(chat);
  return !!sent;
}
