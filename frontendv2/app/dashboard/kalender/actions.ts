"use server";

import { cookies, headers } from "next/headers";
import { revalidatePath } from "next/cache";
import { redirect } from "next/navigation";
import { ACCESS_COOKIE, authBackendUrl } from "@/lib/auth-server";
import { requireProfessional } from "../_professional/server";
import { calendarPath, parseSchedule, todayWib, validDate } from "./calendar";
import { loadDay } from "./server";

export async function selectDay(date: string) {
  if (!validDate(date)) return null;
  const owner = await requireProfessional(calendarPath);
  return loadDay(owner.id, date);
}

export async function changeSchedule(date: string, action: "save" | "reset", data: FormData) {
  if (!(await headers()).get("origin") || !validDate(date) || !(data instanceof FormData)
    || (action !== "save" && action !== "reset")) return "Permintaan tidak valid.";
  await requireProfessional(calendarPath);
  const token = (await cookies()).get(ACCESS_COOKIE)?.value;
  if (!token) return "Sesi sudah berakhir. Silakan masuk kembali.";
  const today = todayWib();
  if (date < today) return "Jadwal yang sudah lewat tidak dapat diubah.";
  const payload = action === "save" ? parseSchedule(date, data, today) : null;
  if (typeof payload === "string") return payload;
  try {
    const response = await fetch(authBackendUrl(payload ? "profile/calendar" : "profile/calendar/" + date), {
      method: payload ? "POST" : "DELETE", cache: "no-store", redirect: "error", signal: AbortSignal.timeout(15000),
      headers: { Accept: "application/json", "X-Client-Type": "web", Authorization: "Bearer " + token,
        ...(payload && { "Content-Type": "application/json" }) },
      body: payload ? JSON.stringify(payload) : undefined,
    });
    if (response.status === 401) return "Sesi sudah berakhir. Silakan masuk kembali.";
    if (response.status === 400 || response.status === 422) return "Periksa tanggal dan kapasitas harian.";
    if (!response.ok || (await response.json()).status !== true) return "Jadwal belum tersimpan. Coba lagi.";
  } catch {
    return "Belum ada konfirmasi dari server. Periksa kalender sebelum mengulangi.";
  }
  revalidatePath(calendarPath, "page");
  revalidatePath(calendarPath + "/" + date + "/edit");
  redirect(calendarPath + "?tanggal=" + date);
}
