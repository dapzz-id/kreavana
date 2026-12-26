import { notFound } from "next/navigation";
import { accountGet, requireAccount } from "@/lib/auth-server";
import { canApply, canManagePerformer, performerRole } from "@/lib/dashboard-role";
import { ownsPackage, type Service, type Profile } from "./model";

export async function requireProfessional(path: string) {
  const account = await requireAccount(path);
  const role = performerRole(account);
  if (!role || !canManagePerformer(account)) notFound();
  return { id: account.id, role, canAccessProjects: canApply(account), canChat: account.permissions?.includes("use_chat") };
}
type Owner = Awaited<ReturnType<typeof requireProfessional>>;

export async function loadProfile(owner: Owner) {
  const profile = await accountGet<Profile & { id: string }>("profile");
  if (!profile || String(profile.id) !== String(owner.id)) return null;
  const { name, username, avatar_url, max_work_capacity, followers_count, application } = profile;
  return { name, username, avatar_url, max_work_capacity, followers_count,
    application: application && { skill_description: application.skill_description, experience: application.experience } };
}

export async function loadServices(owner: Owner) {
  const items = await accountGet<Service[]>("creator-services/mine?category=creator_package");
  return Array.isArray(items) ? items.filter(item => ownsPackage(item, owner.id, owner.role.packageType)) : null;
}
