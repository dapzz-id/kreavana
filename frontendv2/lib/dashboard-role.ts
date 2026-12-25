import type { Account } from "./auth-server";

// The account and opportunity slugs can differ on older records.
const disciplines = {
  mc: { label: "MC", heading: "Acara yang membutuhkan MC", slugs: ["mc"] },
  singer: { label: "Penyanyi", heading: "Peluang untuk penyanyi", slugs: ["singer", "penyanyi"] },
  musician: { label: "Musisi", heading: "Proyek musik dan pertunjukan", slugs: ["musician", "musisi", "tukang_kendang"] },
  talent: {
    label: "Talent & Performer", heading: "Casting dan pertunjukan",
    slugs: ["talent", "performer", "talent_performer", "model", "talent_model", "actor", "aktor", "dancer", "penari", "voice_over", "voiceover", "vo"],
  },
};

export function performerRole(account: Account) {
  if (account.role !== "creator") return;
  const slug = account.sub_role?.trim().toLowerCase().replace(/[ -]+/g, "_");
  return slug ? Object.values(disciplines).find(({ slugs }) => slugs.includes(slug)) : undefined;
}

const institutionKinds = new Set(["corporate", "institution", "school", "sekolah", "kampus", "smk", "universitas", "education", "institusi"]);

export function canExploreOpportunities(account: Account): boolean {
  return !institutionKinds.has(String(account.role || "").toLowerCase()) && !institutionKinds.has(String(account.sub_role || "").toLowerCase());
}

export function roleLabel(account: Account): string {
  const performer = performerRole(account);
  if (performer) return performer.label;
  const sub = String(account.sub_role || "").replaceAll("_", " ").trim();
  if (sub) return sub.charAt(0).toUpperCase() + sub.slice(1);
  return { user: "Klien", creator: "Kreator", admin: "Administrator", marketing: "Marketing" }[account.role || ""] || "Anggota";
}

export function canManagePerformerPortfolio(account: Account) {
  return Boolean(performerRole(account) && account.permissions?.includes("view_dashboard")
    && account.permissions.includes("manage_own_profile"));
}
