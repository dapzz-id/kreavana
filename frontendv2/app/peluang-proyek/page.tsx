import { OpportunityCard } from "@/components/cards";
import { apiGet, Opportunity } from "@/lib/api";
import Link from "next/link";

export const metadata = { title: "Peluang Proyek" };

export default async function Opportunities({ searchParams }: { searchParams: Promise<{ search?: string; type?: string }> }) {
  const query = await searchParams;
  const search = (query.search || "").slice(0, 100);
  const type = query.type === "location" || query.type === "project" ? query.type : undefined;
  const items = await apiGet<Opportunity[]>("opportunities", { search, type, limit: 50 });
  return <div className="shell listing-page"><div className="page-intro"><p className="eyebrow">KREAVANA / PELUANG</p><h1>Ruang untuk <em>berkembang.</em></h1><p>Temukan proyek yang sejalan dengan keahlian dan ambisi Anda.</p></div>
    <form className="search-bar" action="/peluang-proyek"><label htmlFor="search">Cari peluang</label><input id="search" name="search" placeholder="Judul atau kata kunci" defaultValue={search} maxLength={100} />{type && <input type="hidden" name="type" value={type} />}<button type="submit">Cari <span>↗</span></button></form>
    <nav className="filter-row" aria-label="Jenis peluang"><Link className={!type ? "active" : ""} href="/peluang-proyek">Semua peluang</Link><Link className={type === "project" ? "active" : ""} href="/peluang-proyek?type=project">Proyek</Link><Link className={type === "location" ? "active" : ""} href="/peluang-proyek?type=location">Lokasi</Link></nav>
    <div className="results-label"><span>{items?.length ?? 0} peluang ditampilkan</span></div>
    {items?.length ? <div className="opportunity-grid listing-grid">{items.map((item) => <OpportunityCard key={item.id} opportunity={item} />)}</div> : <div className="empty-state">Belum ada peluang yang sesuai dengan pencarian Anda.</div>}
  </div>;
}
