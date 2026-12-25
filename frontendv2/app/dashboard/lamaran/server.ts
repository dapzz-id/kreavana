import { notFound } from "next/navigation";
import { accountGet, requireAccount } from "@/lib/auth-server";
import { canApply, performerRole } from "@/lib/dashboard-role";
import { validId } from "../booking/model";
import { base, belongs, type Application, type Project } from "./model";

export async function applicant(path = base) {
  const account = await requireAccount(path, true);
  const role = performerRole(account);
  if (!role || !canApply(account)) notFound();
  return { owner: String(account.id), role };
}

export async function loadProject(id: string) {
  if (!validId(id)) notFound();
  const project = await accountGet<Project>("opportunities/" + id);
  if (project && project.id !== id) notFound();
  return project;
}

export async function applications(id: string, owner: string) {
  if (!validId(id)) notFound();
  const data = await accountGet<Application[]>("opportunities/" + id + "/applications");
  return Array.isArray(data) ? data.filter(a => validId(a?.id) && belongs(a, owner, id)) : null;
}
