import { notFound } from "next/navigation";
import { accountGet, requireAccount } from "@/lib/auth-server";
import { canManagePerformer } from "@/lib/dashboard-role";
import { root, validId, type Work } from "./portfolio";

export async function requirePortfolio(destination = root) {
  const account = await requireAccount(destination);
  if (!canManagePerformer(account)) notFound();
  return account;
}

export async function loadWorks() {
  const works = await accountGet<Work[]>("portfolio");
  return Array.isArray(works) && works.every(item => validId(item?.id) && typeof item.title === "string") ? works : null;
}
