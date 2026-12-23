import { OpportunityCard } from "@/components/cards";
import { apiGet, Opportunity } from "@/lib/api";
import Link from "next/link";
import { requireAccount } from "@/lib/auth-server";

export const metadata = { title: "Peluang Proyek" };

export default async function Opportunities({ searchParams }: { searchParams: Promise<{ search?: string; type?: string }> }) {
  const query = await searchParams;
  const search = (query.search || "").slice(0, 100);
  const type = query.type === "location" || query.type === "project" ? query.type : undefined;
  const filters = new URLSearchParams({ ...(search ? { search } : {}), ...(type ? { type } : {}) });
  const destination = `/peluang-proyek${filters.size ? `?${filters}` : ""}`;
  await requireAccount(destination, true);
  const items = await apiGet<Opportunity[]>("opportunities", { search, type, limit: 50 });
  return <div className="catalog-page"><div className="shell listing-page"><div className="page-intro"><p className="eyebrow">PELUANG KREAVANA</p><h1>Temukan <span>peluang.</span></h1><p>Jelajahi proyek dan lokasi yang sejalan dengan keahlian serta tujuan Anda.</p></div>
    <form className="search-bar" action="/peluang-proyek"><label className="sr-only" htmlFor="search">Cari peluang</label><span className="catalog-search-icon" aria-hidden="true">⌕</span><input id="search" name="search" placeholder="Cari proyek, lokasi, atau kata kunci..." defaultValue={search} maxLength={100} />{type && <input type="hidden" name="type" value={type} />}<button type="submit">Cari peluang <span aria-hidden="true">↗</span></button></form>
    <nav className="filter-row" aria-label="Jenis peluang"><Link className={!type ? "active" : ""} href="/peluang-proyek">Semua peluang</Link><Link className={type === "project" ? "active" : ""} href="/peluang-proyek?type=project">Proyek</Link><Link className={type === "location" ? "active" : ""} href="/peluang-proyek?type=location">Lokasi</Link></nav>
    <div className="catalog-toolbar"><div className="results-label"><strong>{items?.length ?? 0}</strong> peluang ditampilkan</div></div>
    {items?.length ? <div className="opportunity-grid listing-grid">{items.map((item) => <OpportunityCard key={item.id} opportunity={item} />)}</div> : <div className="empty-state">Belum ada peluang yang sesuai dengan pencarian Anda.</div>}
  </div></div>;
}
