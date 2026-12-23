import Link from "next/link";
import { accountGet, requireAccount } from "@/lib/auth-server";
import { OpportunityMap } from "@/components/opportunity-map";
import type { Opportunity } from "@/lib/api";

export const metadata = { title: "Rekomendasi Peluang" };

export default async function RecommendedOpportunitiesPage() {
  await requireAccount("/dashboard/rekomendasi-peluang", true);
  const locations = await accountGet<Opportunity[]>("opportunities/map");
  return <div className="dash-discovery-page"><div className="dash-discovery-tabs"><Link className="selected" href="/dashboard/rekomendasi-peluang">Peluang lokasi</Link><Link href="/peluang-proyek">Semua peluang</Link><Link href="/kreator">Kreator</Link></div><OpportunityMap items={Array.isArray(locations) ? locations : []} /></div>;
}
