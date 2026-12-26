export const chat = "/dashboard/chat";
export const alerts = "/dashboard/notifikasi";
export type Room = {
  id: string; name: string; username?: string; user_id?: string; isGroup: boolean;
  time: string; unread_count: number; lastMessage?: string;
};
export type Notice = {
  id: string; user_id: string; type: string; title: string; message: string;
  created_at: string; is_read: boolean; data?: Record<string, unknown>;
};
export type Envelope = { ciphertext: string; iv: string; message_keys: { device_id: string; encrypted_key: string }[] };
export type Message = {
  id: string; text: string; type: string; sender: string; time: string; isMe: boolean; isRead: boolean;
  encryption_version: number; ciphertext?: string; iv?: string; key?: string; reply?: string;
};
export type Device = { id: string; spki: string };
export function clean(value: unknown, limit = 2000) {
  if (typeof value !== "string" || value.includes("\0") || value.length > limit) return "";
  return value.trim();
}
export function paginate<T>(rows: T[], index: unknown, size = 10) {
  const pages = Math.max(1, Math.ceil(rows.length / size));
  const page = Math.max(1, Math.min(pages, Math.floor(Number(index)) || 1));
  return { page, pages, items: rows.slice((page - 1) * size, page * size) };
}
export function validEnvelope(input: Envelope, devices: Device[]) {
  const base64 = (v: unknown, max: number) => typeof v === "string" && v.length <= max && v.length % 4 === 0 && /^[a-zA-Z0-9+/]+={0,2}$/.test(v);
  return devices.length > 0 && devices.length <= 50 && base64(input?.iv, 24) && input.iv.length === 24
    && base64(input.ciphertext, 9000) && Array.isArray(input.message_keys) && input.message_keys.length === devices.length
    && devices.every(d => input.message_keys.some(k => k?.device_id === d.id && base64(k.encrypted_key, 1024)));
}
export function destination(n: Notice, canChat: boolean, manage: boolean, explore: boolean) {
  const data = n.data ?? {};
  const uuid = (id: unknown) => typeof id === "string" && /^[a-f0-9]{8}-(?:[a-f0-9]{4}-){3}[a-f0-9]{12}$/i.test(id);
  if (n.type === "message" && canChat && uuid(data.chat_id)) return chat + "/" + data.chat_id;
  if (n.type === "contract" && manage && uuid(data.contract_id)) return "/dashboard/booking/" + data.contract_id;
  if (["wallet", "payment"].includes(n.type) && manage) return "/dashboard/dompet";
  if (n.type === "review" && manage && explore) return "/dashboard/ulasan";
  if (explore && uuid(data.opportunity_id)) return "/peluang-proyek/" + data.opportunity_id;
  return null;
}

// Laravel preserves collection indices when filtering messages hidden by the viewer.
export function historyRows<T>(value: T[] | Record<string, T> | null | undefined) {
  if (Array.isArray(value)) return value;
  if (!value || typeof value !== "object" || !Object.keys(value).every(key => /^\d+$/.test(key))) return null;
  return Object.values(value);
}
