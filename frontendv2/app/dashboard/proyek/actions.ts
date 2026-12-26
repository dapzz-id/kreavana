"use server";

import { cookies, headers } from "next/headers";
import { revalidatePath } from "next/cache";
import { redirect } from "next/navigation";
import { ACCESS_COOKIE, authBackendUrl } from "@/lib/auth-server";
import { base, delivery, permitted, progress } from "./model";
import { load } from "./server";

export async function save(id: string, version: string, action: string, input: FormData) {
  if (!(await headers()).get("origin") || !(input instanceof FormData)) return "Permintaan tidak valid.";
  const { c, a } = await load(id);
  const token = (await cookies()).get(ACCESS_COOKIE)?.value;
  if (!token || !a || !permitted(c, a, action) || !version || version !== c.updated_at)
    return "Proyek berubah atau tidak dapat diperbarui. Periksa kembali detail proyek.";
  const sending = action === "kirim";
  const body = sending ? await delivery(input) : new FormData();
  if (!body) return "Periksa judul, catatan, tautan HTTPS atau format dan ukuran berkas.";
  if (!sending) {
    const value = progress(input.get("progress"));
    if (value === null || value === a.worker_progress) return "Masukkan progres baru dari 0 sampai 99%.";
    body.set("progress", String(value));
    body.set("worker_status", "in_progress");
  }
  const endpoint = "opportunities/applications/" + a.id + (sending ? "/deliverables" : "/progress");
  try {
    const response = await fetch(authBackendUrl(endpoint), {
      method: "POST", body, cache: "no-store", redirect: "error", signal: AbortSignal.timeout(45000),
      headers: { Accept: "application/json", Authorization: "Bearer " + token, "X-Client-Type": "web" },
    });
    if (response.status === 422) return "Data ditolak. Periksa kembali isian dan format berkas.";
    if (!response.ok || (await response.json()).status !== true) return "Perubahan belum dikonfirmasi. Periksa kembali proyek.";
  } catch { return "Server belum merespons. Periksa proyek sebelum mengirim ulang."; }
  const detail = base + "/" + id;
  for (const path of [base, detail, "/dashboard", "/dashboard/booking", "/dashboard/booking/" + id, "/dashboard/kalender"])
    revalidatePath(path);
  redirect(detail);
}
