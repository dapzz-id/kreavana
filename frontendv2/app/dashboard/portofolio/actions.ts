"use server";

import { cookies, headers } from "next/headers";
import { redirect } from "next/navigation";
import { revalidatePath } from "next/cache";
import { ACCESS_COOKIE, authBackendUrl } from "@/lib/auth-server";
import { prepareWork, root, validId } from "./portfolio";
import { requirePortfolio } from "./server";

export async function changeWork(action: "create" | "edit" | "delete", id: string, input: FormData) {
  // Next checks Origin against Host for Server Actions. Require an origin even for direct requests.
  if (!(await headers()).get("origin")) return "Permintaan tidak diizinkan.";
  await requirePortfolio();
  if (!(input instanceof FormData) || !["create", "edit", "delete"].includes(action)
    || (action === "create" ? id !== "" : !validId(id))) return "Permintaan tidak valid.";
  const token = (await cookies()).get(ACCESS_COOKIE)?.value;
  if (!token) return "Sesi berakhir. Silakan masuk kembali.";
  const body = action === "delete" ? undefined : await prepareWork(input);
  if (typeof body === "string") return body;
  // Laravel reads uploaded files on POST and resolves the PUT override.
  if (action === "edit") body?.set("_method", "PUT");
  try {
    const response = await fetch(authBackendUrl(id ? "portfolio/" + id : "portfolio"), {
      method: action === "delete" ? "DELETE" : "POST",
      headers: { Authorization: "Bearer " + token, Accept: "application/json", "X-Client-Type": "web" },
      body, redirect: "error", cache: "no-store", signal: AbortSignal.timeout(30000),
    });
    if (response.status === 401) return "Sesi berakhir. Silakan masuk kembali.";
    if (response.status === 404) return "Karya tidak ditemukan. Muat ulang portofolio.";
    if (response.status === 422) return "Periksa kembali data karya dan format gambar.";
    if (!response.ok || (await response.json()).status !== true) return "Perubahan belum berhasil. Coba lagi.";
  } catch {
    return "Respons server tidak diterima. Periksa portofolio sebelum mencoba lagi.";
  }
  revalidatePath("/dashboard");
  revalidatePath(root);
  redirect(root);
}
