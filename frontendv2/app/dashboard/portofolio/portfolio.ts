export const root = "/dashboard/portofolio";
export const maxImage = 5 * 1024 * 1024;
export type Work = {
  id: string; title: string; category?: string | null; description?: string | null;
  event_date?: string | null; location?: string | null; client_name?: string | null;
  image_url?: string | null;
  verification_status?: "self_reported" | "verified" | "unverified";
  source?: "internal" | "external";
};
export function validId(id: string) {
  return typeof id === "string" && /^[a-f0-9]{8}-(?:[a-f0-9]{4}-){3}[a-f0-9]{12}$/i.test(id);
}

export async function prepareWork(input: FormData) {
  const body = new FormData();
  const limits = { title: 255, category: 100, location: 150, client_name: 150, description: 255, event_date: 10 };
  for (const [key, max] of Object.entries(limits)) {
    const raw = input.get(key) ?? "";
    if (typeof raw !== "string" || raw.includes("\0") || raw.length > max) return "Periksa isi dan panjang setiap kolom.";
    const value = raw.trim();
    if (key === "title" && !value) return "Isi judul karya.";
    if (key === "event_date" && value) {
      const date = new Date(value);
      if (!/^[1-9]\d{3}-\d{2}-\d{2}$/.test(value) || !Number.isFinite(date.valueOf())
        || date.toISOString().slice(0, 10) !== value) return "Tanggal acara tidak valid.";
    }
    body.set(key, value);
  }
  const file = await readImage(input);
  if (typeof file === "string") return file;
  if (file) body.set("image", file, file.name);
  else if (input.get("remove_cover") === "yes") body.set("image_url", "");
  return body;
}

export async function readImage(input: FormData) {
    const file = input.get("image");
    if (!(file instanceof File) || !file.size) return null;
    if (file.size > maxImage) return "Ukuran sampul maksimal 5 MB.";
    const bytes = Buffer.from(await file.slice(0, 12).arrayBuffer());
    const format = bytes.subarray(0, 3).toString("hex") === "ffd8ff" ? "jpeg"
      : bytes.subarray(0, 8).toString("hex") === "89504e470d0a1a0a" ? "png"
      : bytes.toString("ascii", 0, 4) === "RIFF" && bytes.toString("ascii", 8, 12) === "WEBP" ? "webp" : null;
    if (!format || file.type !== "image/" + format) return "Pilih gambar JPG, PNG, atau WebP yang valid.";
    return new File([file], "cover." + format, { type: file.type });
}
