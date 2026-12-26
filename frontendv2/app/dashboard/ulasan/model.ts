export const base = "/dashboard/ulasan";
type Feedback = {
  id: string; creator_id: string; reviewer_id: string; rating: number | string;
  comment?: string; created_at: string; reviewer?: { name: string };
  is_on_time?: boolean | null; delivery_days?: number | null;
};
export type PublicReview = Feedback & { source: "opportunity" | "marketplace"; reference_id: string };
export type ProjectReview = Feedback & {
  opportunity_id: string; dispute_status?: string; is_revealed?: boolean; reveal_at?: string;
};
export type ReviewPage = { items: PublicReview[]; pagination: { total: number; current_page: number; last_page: number } };

export function summarize(items: PublicReview[]) {
  const stars = [0, 0, 0, 0, 0];
  let sum = 0, projects = 0, eligible = 0, onTime = 0;
  for (const item of items) {
    const rating = Number(item.rating);
    sum += rating;
    stars[Math.round(rating) - 1]++;
    if (item.source === "opportunity") {
      projects++;
      if (typeof item.is_on_time === "boolean") {
        eligible++;
        if (item.is_on_time) onTime++;
      }
    }
  }
  return { stars, projects, marketplace: items.length - projects, average: items.length ? sum / items.length : null,
    onTime: eligible ? Math.round(onTime * 100 / eligible) : null, eligible };
}

export function pair(rows: ProjectReview[], project: string, owner: string, client: string) {
  const related = rows.filter(r => r.opportunity_id === project && r.dispute_status !== "removed");
  return {
    received: related.find(r => r.creator_id === owner && r.reviewer_id === client),
    sent: related.find(r => r.reviewer_id === owner && r.creator_id === client),
  };
}
export function canRate(status: string, approved: boolean, sent?: ProjectReview) {
  return approved && !sent && ["completed", "closed"].includes(status);
}
export function canDispute(review?: ProjectReview) {
  return !!review && (!review.dispute_status || ["none", "upheld"].includes(review.dispute_status));
}

function field(value: unknown, min: number, max: number) {
  if (typeof value !== "string" || value.includes("\0") || value.length > max) return null;
  return [...value.trim()].length >= min ? value.trim() : null;
}
export function ratingPayload(data: FormData, client: string) {
  const rating = data.get("rating");
  const comment = field(data.get("comment"), 0, 1000);
  if (typeof rating !== "string" || !/^[1-5]$/.test(rating) || comment === null) return null;
  return { creator_id: client, rating: Number(rating), comment: comment || null };
}
export function appealPayload(data: FormData) {
  const reason = field(data.get("reason"), 10, 1000);
  const evidence = field(data.get("evidence"), 0, 500);
  if (!reason || evidence === null) return null;
  if (!evidence) return { reason };
  try {
    const url = new URL(evidence);
    if (!/^https:\/\//i.test(evidence) || /[\s\\]/.test(evidence) || url.username || url.password || url.href.length > 500) return null;
    return { reason, evidence_url: url.href };
  } catch { return null; }
}
