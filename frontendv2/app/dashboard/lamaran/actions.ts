"use server";

import { cookies, headers } from "next/headers";
import { revalidatePath } from "next/cache";
import { redirect } from "next/navigation";
import { ACCESS_COOKIE, authBackendUrl } from "@/lib/auth-server";
import { todayWib } from "../kalender/calendar";
import { validId } from "../booking/model";
import { applicant, applications, loadProject } from "./server";
import { base, openFor, positions, proposal, reply } from "./model";

export async function send(project: string, application: string | null, data: FormData) {
  if (!(await headers()).get("origin") || !validId(project) || !(data instanceof FormData)
    || (application !== null && !validId(application))) return "Permintaan tidak valid.";
  const destination = base + "/" + project;
  const { owner, role } = await applicant(destination);
  const token = (await cookies()).get(ACCESS_COOKIE)?.value;
  const p = await loadProject(project);
  if (!token || !p || !p.posted_by || p.posted_by === owner) return "Proyek tidak dapat diakses.";
  let path: string;
  let payload;
  if (application) {
    const current = (await applications(project, owner))?.find(a => a.id === application);
    if (!current || p.status !== "open") return "Lamaran tidak tersedia atau proyek sudah ditutup.";
    payload = reply(current, data);
    if (!payload) return "Periksa isian dan muat ulang. Tawaran mungkin sudah berubah.";
    path = "opportunities/applications/" + application + "/respond-counter-offer";
  } else {
    if (!openFor(p, owner, todayWib()) || p.has_applied !== false) return "Proyek ditutup atau lamaran telah dikirim.";
    payload = proposal(data, positions(p, role.slugs));
    if (!payload) return "Periksa posisi, tarif, dan panjang pesan lamaran.";
    path = "opportunities/" + project + "/applications";
  }
  try {
    const response = await fetch(authBackendUrl(path), {
      method: "POST", cache: "no-store", redirect: "error", signal: AbortSignal.timeout(15000),
      headers: { Accept: "application/json", "Content-Type": "application/json",
        Authorization: "Bearer " + token, "X-Client-Type": "web" },
      body: JSON.stringify(payload),
    });
    if (response.status === 409) return "Lamaran untuk posisi ini sudah ada.";
    if (response.status === 401) return "Sesi berakhir. Silakan masuk lagi.";
    if (response.status === 422) return "Periksa isian dan persyaratan proyek.";
    if (!response.ok || (await response.json()).status !== true) return "Belum berhasil. Cek status proyek dan kuota sebelum mencoba lagi.";
  } catch {
    return "Konfirmasi server belum diterima. Periksa status lamaran sebelum mencoba lagi.";
  }
  for (const page of [base, destination, "/dashboard", "/peluang-proyek/" + project]) revalidatePath(page);
  redirect(destination + (application ? "?id=" + application : ""));
}
