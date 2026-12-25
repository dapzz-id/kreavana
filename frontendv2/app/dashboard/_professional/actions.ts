"use server";

import { cookies, headers } from "next/headers";
import { revalidatePath } from "next/cache";
import { redirect } from "next/navigation";
import { ACCESS_COOKIE, authBackendUrl } from "@/lib/auth-server";
import { validId, readImage } from "../portofolio/portfolio";
import { loadProfile, loadServices, requireProfessional } from "./server";
import { packageFields, packagesPath, profileChanges, profilePath } from "./model";

async function send(path: string, method: string, body?: string | FormData) {
  const token = (await cookies()).get(ACCESS_COOKIE)?.value;
  if (!token) return "Sesi berakhir. Silakan masuk kembali.";
  try {
    const response = await fetch(authBackendUrl(path), {
      method, body, redirect: "error", cache: "no-store", signal: AbortSignal.timeout(30000),
      headers: { Accept: "application/json", Authorization: "Bearer " + token, "X-Client-Type": "web",
        ...(typeof body === "string" ? { "Content-Type": "application/json" } : {}) },
    });
    if (response.status === 401) return "Sesi berakhir. Silakan masuk kembali.";
    if (response.status === 422) return path === "profile" ? "Periksa nama dan ketersediaan username." : "Periksa data paket dan foto sampul.";
    if (!response.ok || (await response.json()).status !== true) return "Perubahan ditolak. Muat ulang dan coba lagi.";
  } catch {
    return "Tidak ada konfirmasi dari server. Periksa data sebelum mencoba lagi.";
  }
  revalidatePath("/dashboard", "layout");
  redirect(path === "profile" ? profilePath : packagesPath);
}

export async function updateProfile(data: FormData) {
  if (!(await headers()).get("origin") || !(data instanceof FormData)) return "Permintaan tidak valid.";
  const owner = await requireProfessional(profilePath);
  const current = await loadProfile(owner);
  if (!current) return "Profil gagal dimuat.";
  const changes = profileChanges(data, current);
  if (typeof changes === "string") return changes;
  const photo = await readImage(data);
  if (typeof photo === "string") return photo;
  if (photo) changes.avatar_url = "data:" + photo.type + ";base64," + Buffer.from(await photo.arrayBuffer()).toString("base64");
  if (!Object.keys(changes).length) return "Belum ada perubahan.";
  return send("profile", "PUT", JSON.stringify(changes));
}

export async function changeService(action: "create" | "edit" | "delete", id: string, data: FormData) {
  if (!(await headers()).get("origin") || !(data instanceof FormData) || !["create", "edit", "delete"].includes(action)
    || (action === "create" ? id !== "" : !validId(id))) return "Permintaan tidak valid.";
  const owner = await requireProfessional(packagesPath);
  const previous = id ? (await loadServices(owner))?.find(item => item.id === id) : null;
  if (id && !previous) return "Paket tidak tersedia. Muat ulang halaman.";
  const path = id ? "creator-services/" + id : "creator-services";
  if (action === "delete") return send(path, "DELETE");
  const body = packageFields(data, previous?.package_type ?? owner.role.packageType);
  if (typeof body === "string") return body;
  const image = await readImage(data);
  if (typeof image === "string") return image;
  if (!image && !previous?.thumbnail_url) return "Pilih foto sampul paket.";
  if (image) body.set("thumbnail", image, image.name);
  if (previous) body.set("_method", "PUT");
  return send(path, "POST", body);
}
