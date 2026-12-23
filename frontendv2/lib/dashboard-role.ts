import type { Account } from "./auth-server";

const institutionKinds = new Set(["corporate", "institution", "school", "sekolah", "kampus", "smk", "universitas", "education", "institusi"]);

export function canExploreOpportunities(account: Account): boolean {
  return !institutionKinds.has(String(account.role || "").toLowerCase()) && !institutionKinds.has(String(account.sub_role || "").toLowerCase());
}

export function roleLabel(account: Account): string {
  const sub = String(account.sub_role || "").replaceAll("_", " ").trim();
  if (sub) return sub.charAt(0).toUpperCase() + sub.slice(1);
  return { user: "Klien", creator: "Kreator", admin: "Administrator", marketing: "Marketing" }[account.role || ""] || "Anggota";
}
