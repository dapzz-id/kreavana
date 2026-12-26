"use server";

import { cookies, headers } from "next/headers";
import { revalidatePath } from "next/cache";
import { redirect } from "next/navigation";
import { ACCESS_COOKIE, authBackendUrl } from "@/lib/auth-server";
import { requireProfessional } from "../_professional/server";
import { validId } from "../booking/model";
import { base, amount, validAccount, validPin, type Quote } from "./model";

async function request(path: string, payload?: Record<string, unknown>) {
  await requireProfessional(base);
  const token = (await cookies()).get(ACCESS_COOKIE)?.value;
  if (!token || !(await headers()).get("origin")) return null;
  try {
    return await fetch(authBackendUrl("wallet/" + path), {
      method: payload ? "POST" : "DELETE", redirect: "error", cache: "no-store",
      headers: { Authorization: "Bearer " + token, Accept: "application/json", "Content-Type": "application/json", "X-Client-Type": "web" },
      body: payload ? JSON.stringify(payload) : undefined, signal: AbortSignal.timeout(15000),
    });
  } catch { return null; }
}

export async function preview(provider: string, input: string): Promise<Quote | null> {
  const value = amount(input);
  if (!validId(provider) || !value) return null;
  const res = await request("performer/quote", { provider_id: provider, amount: value });
  if (!res?.ok) return null;
  const body = await res.json();
  const q = body.data;
  return body.status === true && typeof q?.provider === "string" && Number.isFinite(q.fee) && Number.isFinite(q.net)
    ? { provider: q.provider, fee: q.fee, net: q.net } : null;
}

export async function change(action: "pin" | "cancel" | "queue", form: FormData) {
  if (!(form instanceof FormData)) return "Permintaan tidak valid.";
  const key = form.get("key");
  const pin = form.get("pin");
  let res;
  if (action === "pin") {
    if (!validPin(pin, true) || pin !== form.get("confirm")) return "PIN harus sama dan terdiri dari 6–8 angka.";
    res = await request("set-pin", { pin });
  } else if (action === "cancel" && validId(key)) {
    res = await request("performer/requests/" + key);
  } else if (action === "queue" && validId(key)) {
    const provider = form.get("provider_id");
    const value = amount(form.get("amount"));
    const number = form.get("account_number");
    if (!validPin(pin) || !validId(provider) || !value || !validAccount(number)) return "Periksa tujuan, nominal, dan PIN.";
    res = await request("performer/requests", { request_key: key, pin, amount: value, provider_id: provider,
      provider: form.get("provider"), fee: form.get("fee"), account_number: number });
  } else return "Permintaan tidak valid.";
  if (res?.status === 429) return "Terlalu banyak percobaan. Tunggu satu menit.";
  if (res?.status === 403) return "PIN atau akses tidak valid.";
  if (res?.status === 409) return "Ada permintaan sebelumnya atau estimasi berubah. Muat ulang dompet.";
  if (res?.status === 422) return "Periksa saldo, batas transaksi, dan status PIN.";
  if (!res?.ok || (await res.json()).status !== true) return "Belum ada konfirmasi. Periksa dompet sebelum mencoba lagi.";
  revalidatePath(base, "layout");
  redirect(action === "pin" ? base + "/tarik" : base + "?tab=requests");
}
