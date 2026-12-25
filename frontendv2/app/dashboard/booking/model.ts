export const base = "/dashboard/booking";
export type Contract = {
  id: string; creator_id: string; client_id: string; client?: { name: string } | null;
  title: string; contract_number?: string; description?: string; terms?: string;
  dynamic_terms?: unknown; payment_terms?: unknown; agreed_price: string; contract_status: string; work_status: string;
  creator_approved: boolean; client_approved: boolean; updated_at: string;
  scheduled_start_date?: string; scheduled_end_date?: string; deadline?: string;
  revision_notes?: string; cancel_reason?: string; payment_status?: string;
  client_signed_at?: string; creator_signed_at?: string;
};

export function validId(id: unknown): id is string {
  return typeof id === "string" && /^[a-f0-9]{8}-(?:[a-f0-9]{4}-){3}[a-f0-9]{12}$/i.test(id);
}

export function owns(c: Contract, owner: string | number) {
  return validId(c?.id) && validId(c.creator_id) && c.creator_id === String(owner)
    && validId(c.client_id) && c.creator_id !== c.client_id;
}

const labels = new Map(Object.entries({
  draft: "Draf", proposed: "Diajukan", approved: "Disetujui", active: "Aktif",
  escrow_paid: "Dana dititipkan", cancel_requested: "Pembatalan diajukan", disputed: "Dalam sengketa",
  pending: "Menunggu", scheduled: "Terjadwal", in_progress: "Berjalan", submitted: "Dikirim",
  review: "Ditinjau", revision: "Revisi", completed: "Selesai", done: "Selesai", cancelled: "Dibatalkan",
  unpaid: "Belum dibayar", paid: "Lunas", partial: "Dibayar sebagian", dp_paid: "DP dibayar",
}));
export const label = (value: string) => labels.get(value) ?? value;
export const filters = { semua: "Semua", masuk: "Pengajuan", aktif: "Aktif", kendala: "Pembatalan & sengketa", arsip: "Arsip" };
export function group(c: Contract) {
  if (["cancel_requested", "disputed"].includes(c.contract_status)) return "kendala";
  if (["completed", "cancelled"].includes(c.contract_status) || ["done", "completed", "cancelled"].includes(c.work_status)) return "arsip";
  if (["draft", "proposed"].includes(c.contract_status)) return "masuk";
  if (["approved", "escrow_paid", "active"].includes(c.contract_status)) return "aktif";
}

export const actions = {
  approve: "Setujui kontrak", start: "Konfirmasi jadwal & mulai kerja",
  submit_work: "Ajukan untuk ditinjau", request_cancellation: "Ajukan pembatalan",
  confirm_cancellation: "Setujui pembatalan klien",
};
export type Action = keyof typeof actions;

export function choices(c: Contract): Action[] {
  const result: Action[] = [];
  if (!["pending", "scheduled", "in_progress", "submitted", "review", "revision"].includes(c.work_status)) return result;
  if (c.contract_status === "cancel_requested") return ["confirm_cancellation"];
  const stage = group(c);
  if (stage !== "aktif" && stage !== "masuk") return result;
  if (c.contract_status === "draft" && c.creator_approved === false) result.push("approve");
  if (stage === "aktif") {
    if (c.work_status === "scheduled") result.push("start");
    if (["in_progress", "revision"].includes(c.work_status)) result.push("submit_work");
  }
  result.push("request_cancellation");
  return result;
}

export function command(c: Contract, action: Action, reason: unknown) {
  if (!choices(c).includes(action)) return null;
  if (action === "start") return { path: "confirm-schedule", body: {} };
  if (action === "request_cancellation") {
    if (typeof reason !== "string" || !reason.trim() || reason.length > 1000 || reason.includes("\0")) return null;
    return { path: "transitions", body: { transition: action, metadata: { reason: reason.trim() } } };
  }
  return { path: "transitions", body: { transition: action } };
}

// Laravel serializes local date casts as midnight converted to UTC.
export function day(value?: string) {
  if (!value || !Number.isFinite(Date.parse(value))) return "";
  return new Intl.DateTimeFormat("sv-SE", { timeZone: "Asia/Jakarta" }).format(new Date(value));
}
export function dateText(value?: string) {
  const iso = day(value);
  return iso ? new Date(iso).toLocaleDateString("id-ID", { timeZone: "UTC", day: "numeric", month: "short", year: "numeric" }) : "Belum ditentukan";
}
export function period(c: Contract) {
  const start = dateText(c.scheduled_start_date);
  const end = dateText(c.scheduled_end_date);
  return start === end ? start : start + " – " + end;
}
export function price(value: string) {
  return value != null && Number.isFinite(Number(value))
    ? new Intl.NumberFormat("id-ID", { style: "currency", currency: "IDR", minimumFractionDigits: 0 }).format(Number(value)) : "—";
}

export function matches(c: Contract, filter: string, query: string, date: string) {
  const end = day(c.scheduled_end_date);
  return (filter === "semua" || group(c) === filter)
    && (!date || (!!day(c.scheduled_start_date) && day(c.scheduled_start_date) <= date && end >= date))
    && (!query || [c.title, c.contract_number, c.client?.name].some(text => text?.toLowerCase().includes(query.toLowerCase())));
}
