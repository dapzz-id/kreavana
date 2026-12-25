import { notFound } from "next/navigation";
import { accountGet, requireAccount } from "@/lib/auth-server";
import { canManagePerformerPortfolio } from "@/lib/dashboard-role";
import { root, type Work } from "./portfolio";

export async function requirePortfolio(destination = root) {
  const account = await requireAccount(destination);
  if (!canManagePerformerPortfolio(account)) notFound();
  return account;
}

export async function loadWorks() {
  const works = await accountGet<Work[]>("portfolio");
  return Array.isArray(works) ? works : null;
}
