import { notFound } from "next/navigation";
import { accountGet } from "@/lib/auth-server";
import { owns, validId } from "../booking/model";
import { applicant, applications } from "../lamaran/server";
import { base, type Assignment, type Project } from "./model";

export async function load(id: string) {
  if (!validId(id)) notFound();
  const { owner, role } = await applicant(base + "/" + id);
  const c = await accountGet<Project>("contracts/" + id);
  if (!c || c.id !== id || !owns(c, owner)) notFound();
  const entries = validId(c.opportunity_id) ? await applications(c.opportunity_id, owner) : null;
  const approved = entries?.filter(item => item.status === "approved");
  const a = approved?.length === 1 ? approved[0] as Assignment : undefined;
  return { c, a, role };
}
