export const base = "/dashboard/lamaran";

export type Project = {
  id: string; posted_by: string; title: string; type: string; status: string;
  has_applied: boolean; requirements?: { sub_role_slug: string; notes?: string }[];
  sub_role_slug?: string; event_progress: number; deadline?: string; event_start_date?: string;
  event_date?: string; budget_range?: string; location?: string; description?: string;
  poster?: { name: string };
};
export type Application = {
  id: string; opportunity_id: string; creator_id: string; status: string; sub_role_slug: string;
  pitch_message: string; questions_notes?: string; bid_price?: number; created_at: string;
  counter_offer_status?: string; counter_offer_price?: number; counter_offer_notes?: string;
  counter_offer_by?: string; rejection_reason?: string; agreed_price?: number;
};

export function positions(project: Project, slugs: string[]) {
  const roles = project.requirements?.length ? project.requirements.map(r => r.sub_role_slug) : [project.sub_role_slug];
  return [...new Set(roles.filter((slug): slug is string => !!slug && slugs.includes(slug)))];
}

export function openFor(p: Project, owner: string, today: string) {
  const start = p.event_start_date || p.event_date;
  return !!p.posted_by && p.posted_by !== owner && p.type === "project" && p.status === "open"
    && p.event_progress === 0 && (!start || start >= today) && (!p.deadline || p.deadline >= today);
}

export function belongs(a: Application, owner: string, project: string) {
  return a.creator_id === owner && a.opportunity_id === project;
}

export function incoming(a: Application) {
  return a.status === "under_consideration" && a.counter_offer_status === "pending"
    && a.counter_offer_by === "client" && Number.isFinite(a.counter_offer_price) && Number(a.counter_offer_price) > 0;
}

const labels = new Map(Object.entries({
  approved: "Disetujui", rejected: "Ditolak", withdrawn: "Ditarik", cancelled: "Dibatalkan",
  pending: "Menunggu tinjauan", under_consideration: "Dipertimbangkan",
}));
export function status(a: Application) {
  if (incoming(a)) return "Perlu jawabanmu";
  if (a.status === "under_consideration") {
    if (a.counter_offer_status === "accepted") return "Tarif disepakati";
    if (a.counter_offer_status === "declined") return "Tawaran ditolak";
    if (a.counter_offer_by === "creator" && a.counter_offer_status === "pending") return "Menunggu klien";
  }
  return labels.get(a.status) ?? a.status;
}

function amount(value: unknown) {
  return typeof value === "string" && /^[1-9]\d{0,12}$/.test(value) ? Number(value) : null;
}
function text(value: unknown, min: number, max: number) {
  if (typeof value !== "string" || value.includes("\0")) return null;
  const trimmed = value.trim();
  return Array.from(trimmed).length >= min && trimmed.length <= max ? trimmed : null;
}
export function proposal(data: FormData, roles: string[]) {
  const slug = data.get("role");
  const pitch = text(data.get("pitch"), 10, 2000);
  const notes = text(data.get("notes"), 0, 1000);
  const bid = amount(data.get("price"));
  if (typeof slug !== "string" || !roles.includes(slug) || !pitch || notes === null || !bid) return null;
  return { sub_role_slug: slug, pitch_message: pitch, questions_notes: notes || null, bid_price: bid };
}

export function reply(a: Application, data: FormData) {
  if (!incoming(a) || data.get("expected") !== String(a.counter_offer_price)
    || data.get("previousNotes") !== (a.counter_offer_notes ?? "")) return null;
  const action = data.get("action");
  if (action === "accept" || action === "decline") return { action };
  const price = amount(data.get("price"));
  const notes = text(data.get("notes"), 0, 1000);
  if (action !== "counter" || !price || notes === null) return null;
  return { action, counter_offer_price: price, counter_offer_notes: notes || null };
}
