import { AffiliationPanel, type AffiliatesPageData, type ReputationSummary } from "@/components/affiliation-panel";
import { accountGet, requireAccount } from "@/lib/auth-server";
import { roleLabel } from "@/lib/dashboard-role";

export const metadata = { title: "Afiliasi & Reputasi Organisasi" };

const orgKinds = new Set([
  "corporate", "company", "business", "perusahaan", "bisnis", "enterprise", "b2b",
  "institution", "institusi", "school", "sekolah", "kampus", "campus", "education", "universitas", "smk",
  "government", "govt", "pemerintah", "instansi", "dinas", "bumn", "kementerian",
]);

export default async function AffiliationPage() {
  const account = await requireAccount("/dashboard/afiliasi");
  const role = String(account.role || "").toLowerCase();
  const subRole = String(account.sub_role || "").toLowerCase();
  const isOrganization = orgKinds.has(role) || orgKinds.has(subRole) || Boolean(account.institution_code);

  const [reputation, affiliates] = isOrganization
    ? await Promise.all([
        accountGet<ReputationSummary>(`institutions/${encodeURIComponent(String(account.id))}/reputation?top_limit=10`),
        accountGet<AffiliatesPageData>("institutions/affiliates?page=1&per_page=10"),
      ])
    : [null, null];

  return (
    <div className="dash-content">
      <div className="dash-topline">
        <span>RUANG KERJA <i>/</i> AFILIASI</span>
        <span>{roleLabel(account).toUpperCase()}</span>
      </div>
      <AffiliationPanel
        account={account}
        isOrganization={isOrganization}
        initialReputation={reputation}
        initialAffiliates={affiliates}
      />
    </div>
  );
}
