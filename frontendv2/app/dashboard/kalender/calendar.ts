export const calendarPath = "/dashboard/kalender";
export const labels = {
  Available: "Tersedia", Limited: "Terbatas", Busy: "Sibuk", Full: "Penuh", Unavailable: "Tutup",
};
export type Status = keyof typeof labels;
export type Day = { date: string; availability_status: Status };
export type Detail = Day & {
  effective_capacity: number | null;
  booking_count: number;
  remaining_capacity: number | null;
  notes: string | null;
};
export type Override = { date: string; is_unavailable: boolean; max_capacity: number | null; notes: string | null };

export function todayWib(now = new Date()) {
  return new Intl.DateTimeFormat("sv-SE", { timeZone: "Asia/Jakarta" }).format(now);
}

export function validDate(value: unknown): value is string {
  if (typeof value !== "string" || !/^[1-9]\d{3}-\d{2}-\d{2}$/.test(value)) return false;
  const parsed = new Date(value);
  return Number.isFinite(parsed.valueOf()) && parsed.toISOString().slice(0, 10) === value;
}

export function dateLabel(date: string, monthOnly = false) {
  return new Date(date).toLocaleDateString("id-ID", {
    timeZone: "UTC", month: "long", year: "numeric",
    ...(!monthOnly && { day: "numeric", weekday: "long" }),
  });
}

export function monthOf(date: string) {
  const start = date.slice(0, 7) + "-01";
  const first = new Date(start);
  const year = first.getUTCFullYear();
  const month = first.getUTCMonth();
  const length = new Date(Date.UTC(year, month + 1, 0)).getUTCDate();
  const days = Array.from({ length }, (_, i) => start.slice(0, 8) + String(i + 1).padStart(2, "0"));
  const adjacent = (shift: number) => new Date(Date.UTC(year, month + shift, 1)).toISOString().slice(0, 10);
  return { start, end: days[length - 1], days, offset: (first.getUTCDay() + 6) % 7,
    previous: adjacent(-1), next: adjacent(1) };
}

export function knownStatus(status: unknown): status is Status {
  return typeof status === "string" && Object.hasOwn(labels, status);
}

export function parseSchedule(date: string, data: FormData, today: string): Override | string {
  if (!validDate(date) || date < today) return "Pilih hari ini atau tanggal mendatang.";
  const mode = data.get("mode");
  const raw = data.get("capacity");
  const note = data.get("notes");
  if (mode !== "closed" && mode !== "custom" && mode !== "default") return "Pilih pengaturan jadwal.";
  if (mode === "custom" && (typeof raw !== "string" || !/^[1-9]\d{0,4}$/.test(raw) || Number(raw) > 10000))
    return "Kapasitas harian harus berupa angka bulat dari 1 hingga 10.000.";
  if (typeof note !== "string" || note.length > 500 || note.includes("\0")) return "Catatan maksimal 500 karakter.";
  return { date, is_unavailable: mode === "closed", max_capacity: mode === "custom" ? Number(raw) : null, notes: note.trim() || null };
}
