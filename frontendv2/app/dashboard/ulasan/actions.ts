"use server";

import { cookies, headers } from "next/headers";
import { revalidatePath } from "next/cache";
import { redirect } from "next/navigation";
import { ACCESS_COOKIE, authBackendUrl } from "@/lib/auth-server";
import { validId } from "../booking/model";
import { context } from "./server";
import { appealPayload, base, canDispute, ratingPayload } from "./model";

export async function submit(id: string, target: string, mode: "nilai" | "banding", data: FormData) {
  if (!(await headers()).get("origin") || !(data instanceof FormData) || !validId(target)) return "Permintaan tidak valid.";
  const current = await context(id);
  const token = (await cookies()).get(ACCESS_COOKIE)?.value;
  if (!current || !token) return "Ulasan tidak dapat dimuat. Periksa sesi dan coba lagi.";
  const { project, rate, received } = current;
  let payload, path;
  if (mode === "nilai" && rate && target === project.posted_by) {
    payload = ratingPayload(data, project.posted_by);
    path = "opportunities/" + id + "/reviews";
  } else if (mode === "banding" && received?.id === target && canDispute(received)) {
    payload = appealPayload(data);
    path = "reviews/" + received.id + "/dispute";
  } else return "Status ulasan berubah. Periksa kembali detail proyek.";
  if (!payload) return "Periksa nilai, panjang pesan, atau tautan bukti.";
  try {
    const res = await fetch(authBackendUrl(path), {
      method: "POST", cache: "no-store", redirect: "error", signal: AbortSignal.timeout(15000),
      headers: { Accept: "application/json", "Content-Type": "application/json", Authorization: "Bearer " + token, "X-Client-Type": "web" },
      body: JSON.stringify(payload),
    });
    if (res.status === 403) return "Akses ditolak. Akun satu organisasi atau tim tidak dapat saling menilai.";
    if (res.status === 422 || res.status === 400) return "Pengajuan ditolak. Periksa isian dan pastikan belum pernah dikirim.";
    if (!res.ok || (await res.json()).status !== true) return "Pengajuan belum dikonfirmasi. Periksa detail ulasan.";
  } catch { return "Koneksi terputus. Periksa ulasan sebelum mengirim ulang."; }
  revalidatePath(base, "layout");
  redirect(base + "/" + id);
}
