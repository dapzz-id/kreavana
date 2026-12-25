"use server";

import { cookies, headers } from "next/headers";
import { revalidatePath } from "next/cache";
import { accountGet, ACCESS_COOKIE, authBackendUrl } from "@/lib/auth-server";
import { requireProfessional } from "../_professional/server";
import { base, command, owns, validId, type Action, type Contract } from "./model";

export async function updateBooking(id: string, version: string, action: Action, reason: string) {
  if (!validId(id) || !(await headers()).get("origin")) return "Permintaan tidak valid.";
  const owner = await requireProfessional(base + "/" + id);
  const token = (await cookies()).get(ACCESS_COOKIE)?.value;
  const path = "contracts/" + id;
  const current = await accountGet<Contract>(path);
  if (!token || !current || current.id !== id || !owns(current, owner.id)) return "Kontrak tidak dapat diakses.";
  if (!version || current.updated_at !== version) return "Kontrak berubah. Muat ulang sebelum melanjutkan.";
  const request = command(current, action, reason);
  if (!request) return "Tindakan tidak tersedia. Periksa status dan isianmu.";
  try {
    const response = await fetch(authBackendUrl(path + "/" + request.path), {
      method: "POST", redirect: "error", cache: "no-store", signal: AbortSignal.timeout(15000),
      headers: { Accept: "application/json", "Content-Type": "application/json",
        "X-Client-Type": "web", Authorization: "Bearer " + token },
      body: JSON.stringify(request.body),
    });
    if (response.status === 409) return "Jadwal bentrok atau kapasitas tidak cukup. Periksa kalender.";
    if (response.status === 403 && action === "confirm_cancellation") return "Hanya pihak lain yang bisa menyetujui permintaan pembatalan.";
    if (!response.ok || (await response.json()).status !== true) return "Perubahan belum dikonfirmasi. Muat ulang untuk memeriksa status terbaru.";
  } catch {
    return "Tidak ada konfirmasi server. Periksa status kontrak sebelum mencoba lagi.";
  }
  for (const route of [base, base + "/" + id, "/dashboard", "/dashboard/kalender"]) revalidatePath(route);
  return null;
}
