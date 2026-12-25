export const profilePath = "/dashboard/profil-profesional";
export const packagesPath = "/dashboard/paket-layanan";

export type Profile = {
  name: string; username?: string | null; avatar_url?: string | null; max_work_capacity?: number | null;
  followers_count?: number; application?: { skill_description?: string; experience?: string } | null;
};
export type Service = {
  id: string; creator_id: string; category: string; package_type: string; title: string;
  price: string | number; description?: string; duration_info?: string; thumbnail_url?: string;
  status: string; review_note?: string;
};

export function ownsPackage(item: Service, userId: string | number, type: string) {
  return String(item.creator_id) === String(userId) && item.category === "creator_package"
    && (item.package_type === type || (type === "talent_tarif" && item.package_type === "talent_profil"));
}

function field(data: FormData, key: string, max: number) {
  const value = data.get(key);
  return typeof value === "string" && value.length <= max && !value.includes("\0") ? value.trim() : null;
}

export function profileChanges(data: FormData, current: Profile) {
  const name = field(data, "name", 100);
  const username = field(data, "username", 50)?.toLowerCase();
  const capacity = field(data, "capacity", 5);
  if (!name || name.length < 2) return "Nama harus terdiri dari 2–100 karakter.";
  if ((!username && current.username) || (username && !/^[a-z0-9_.-]{3,50}$/.test(username)))
    return "Gunakan 3–50 huruf, angka, titik, garis bawah, atau tanda hubung untuk username.";
  if (capacity === null || !/^\d{0,5}$/.test(capacity) || Number(capacity) > 10000)
    return "Kapasitas harus berupa bilangan bulat dari 0 sampai 10.000.";
  const limit = capacity === "" ? null : Number(capacity);
  const changes: Record<string, string | number | null> = {};
  if (name !== current.name) changes.name = name;
  if (username && username !== current.username) changes.username = username;
  if (limit !== (current.max_work_capacity ?? null)) changes.max_work_capacity = limit;
  return changes;
}

export function packageFields(data: FormData, type: string) {
  const title = field(data, "title", 200);
  const price = field(data, "price", 13);
  const duration = field(data, "duration_info", 100);
  const description = field(data, "description", 4000);
  if (!title || !duration || description === null) return "Periksa nama paket, durasi, dan deskripsi.";
  if (!price || !/^\d{1,13}$/.test(price)) return "Isi tarif dalam rupiah bulat, maksimal 13 digit.";
  const body = new FormData();
  body.set("category", "creator_package");
  body.set("package_type", type);
  body.set("title", title);
  body.set("duration_info", duration);
  body.set("description", description);
  body.set("price", price);
  return body;
}
