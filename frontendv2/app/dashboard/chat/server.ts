import { createPublicKey } from "node:crypto";
import { cookies } from "next/headers";
import { notFound } from "next/navigation";
import { ACCESS_COOKIE, accountGet, authBackendUrl, requireAccount } from "@/lib/auth-server";
import { performerRole } from "@/lib/dashboard-role";
import { validId } from "../booking/model";
import { alerts, chat, historyRows, type Room, type Notice, type Device, type Message } from "./model";

export async function access(path = chat) {
  const account = await requireAccount(path);
  const role = performerRole(account);
  const permissions = account.permissions;
  if (!role || !permissions?.includes("view_dashboard") || (path !== alerts && !permissions.includes("use_chat"))) notFound();
  return { owner: String(account.id), role, permissions };
}
export async function rooms() {
  const rows = await accountGet<Room[]>("chats");
  return Array.isArray(rows) ? rows.filter(r => validId(r?.id)) : null;
}
export async function member(id: string) {
  if (!validId(id)) notFound();
  const { owner } = await access(chat + "/" + id);
  const room = (await rooms())?.find(r => r.id === id);
  if (!room) notFound();
  return { room, owner };
}
export async function notices(owner: string) {
  const rows = await accountGet<Notice[]>("notifications");
  return Array.isArray(rows) ? rows.filter(n => validId(n?.id) && n.user_id === owner) : null;
}
export async function api(path: string, method: "GET" | "POST" | "PUT" | "DELETE", body?: unknown, device?: string) {
  const token = (await cookies()).get(ACCESS_COOKIE)?.value;
  if (!token) return null;
  try {
    const res = await fetch(authBackendUrl(path), {
      method, cache: "no-store", redirect: "error", signal: AbortSignal.timeout(15000),
      headers: { Accept: "application/json", Authorization: "Bearer " + token, "X-Client-Type": "web",
        ...(body !== undefined ? { "Content-Type": "application/json" } : {}), ...(device && { "X-Device-ID": device }) },
      body: body ? JSON.stringify(body) : undefined,
    });
    const result = res.ok ? await res.json() : null;
    return result?.status === true ? result : null;
  } catch { return null; }
}

type Raw = Message & { reply_to?: { id: string }; message_keys?: { device_id: string; encrypted_key: string }[] };
export async function messages(id: string, device?: string) {
  const rows = historyRows<Raw>((await api("chats/" + id + "/messages", "GET", undefined, device))?.data);
  if (!Array.isArray(rows)) return null;
  return rows.filter(m => validId(m?.id)).map((m): Message => ({
    id: m.id, type: m.type, time: m.time, sender: m.sender, isMe: m.isMe, isRead: m.isRead,
    text: m.encryption_version ? "" : m.text, encryption_version: m.encryption_version,
    ciphertext: m.ciphertext, iv: m.iv, reply: m.reply_to?.id,
    key: m.message_keys?.find(k => k.device_id === device)?.encrypted_key,
  }));
}

export async function recipients(room: Room, owner: string) {
  const rows = await accountGet<{user_id: string; device_id: string; public_key: string}[]>("chats/" + room.id + "/devices");
  const members = room.isGroup ? await accountGet<{id: string}[]>("groups/" + room.id + "/members") : null;
  const ids = room.isGroup ? members?.map(m => m.id) : [owner, room.user_id];
  if (!Array.isArray(rows) || !ids?.includes(owner) || ids.length < 2 || !ids.every(validId)) return null;
  const devices: Device[] = [];
  const covered = new Set<string>();
  try {
    for (const row of rows) {
      if (!ids.includes(row.user_id)) continue;
      if (!validId(row.device_id) || devices.some(d => d.id === row.device_id) || row.public_key.length > 4096) return null;
      const key = createPublicKey(row.public_key);
      if (key.asymmetricKeyType !== "rsa" || (key.asymmetricKeyDetails?.modulusLength ?? 0) < 2048) return null;
      devices.push({ id: row.device_id, spki: key.export({ type: "spki", format: "der" }).toString("base64") });
      covered.add(row.user_id);
    }
  } catch { return null; }
  if (devices.length > 50) return null;
  return { devices, complete: ids.every(id => covered.has(id!)), noPeer: covered.size === 1 && covered.has(owner) };
}
