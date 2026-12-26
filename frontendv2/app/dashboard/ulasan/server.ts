import { notFound } from "next/navigation";
import { accountGet } from "@/lib/auth-server";
import { applicant, applications, loadProject } from "../lamaran/server";
import { validId } from "../booking/model";
import { base, canRate, pair, type ProjectReview, type ReviewPage } from "./model";

export async function receivedPage(owner: string, page: number) {
  const result = await accountGet<ReviewPage>("creators/" + encodeURIComponent(owner) + "/reviews?per_page=100&page=" + page);
  if (!result?.pagination || !Array.isArray(result.items) || !result.items.every(r =>
    r.creator_id === owner && ["opportunity", "marketplace"].includes(r.source)
    && Number(r.rating) >= 1 && Number(r.rating) <= 5)) return null;
  return result;
}

export async function context(id: string) {
  if (!validId(id)) notFound();
  const { owner, role } = await applicant(base + "/" + id);
  const project = await loadProject(id);
  if (!project || !validId(project.posted_by) || project.posted_by === owner) notFound();
  const [reviews, entries] = await Promise.all([
    accountGet<ProjectReview[]>("opportunities/" + id + "/reviews"),
    project.has_applied ? applications(id, owner) : null,
  ]);
  if (!Array.isArray(reviews)) return null;
  const { sent, received } = pair(reviews, id, owner, project.posted_by);
  const approved = entries?.some(a => a.status === "approved") ?? false;
  if (!sent && !received && !approved) {
    if (project.has_applied && !entries) return null;
    notFound();
  }
  const hiddenUntil = !sent?.is_revealed && sent?.reveal_at && Date.parse(sent.reveal_at) > Date.now() ? sent.reveal_at : null;
  return { role, project, received, sent, hiddenUntil, rate: canRate(project.status, approved, sent) };
}
