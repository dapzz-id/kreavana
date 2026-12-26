import { accountGet } from "@/lib/auth-server";
import { requireProfessional } from "../_professional/server";
import { base, type Wallet } from "./model";

export async function wallet(path = base, view = "all", index?: string) {
  const { role } = await requireProfessional(path);
  const page = Math.min(100000, Math.max(1, Math.floor(Number(index)) || 1));
  const data = await accountGet<Wallet>("wallet/performer?view=" + view + "&page=" + page);
  return { role, data: data && Array.isArray(data.history?.data) ? data : null };
}
