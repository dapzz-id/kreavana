import type { Account } from "./auth-server";

// The account and opportunity slugs can differ on older records.
const disciplines = {
  mc: { label: "MC", heading: "Acara yang membutuhkan MC", slugs: ["mc"],
    packageType: "mc_tarif", brief: "Jelaskan jenis acara, bahasa, persiapan susunan acara, dan batas waktu memandu." },
  singer: { label: "Penyanyi", heading: "Peluang untuk penyanyi", slugs: ["singer", "penyanyi"],
    packageType: "singer_tarif", brief: "Cantumkan genre, jumlah lagu, permintaan lagu khusus, dan kebutuhan pengiring." },
  musician: { label: "Musisi", heading: "Proyek musik dan pertunjukan", slugs: ["musician", "musisi", "tukang_kendang"],
    packageType: "musik_paket", brief: "Jelaskan instrumen, jumlah pemain, jumlah set, dan peralatan yang disediakan." },
  talent: {
    label: "Talent & Performer", heading: "Casting dan pertunjukan",
    packageType: "talent_tarif", brief: "Jelaskan peran, jumlah sesi atau rekaman, revisi, dan hak penggunaan materi.",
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

export function canManagePerformer(account: Account) {
  return Boolean(performerRole(account) && account.permissions?.includes("view_dashboard")
    && account.permissions.includes("manage_own_profile"));
}

export function canApply(account: Account) {
  return canManagePerformer(account) && account.permissions?.includes("view_opportunities") === true;
}
