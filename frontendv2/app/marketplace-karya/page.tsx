import { MarketplaceCard } from "@/components/cards";
import { Pagination } from "@/components/pagination";
import { apiGet, asPage, MarketplaceItem, Page } from "@/lib/api";
import Link from "next/link";

export const metadata = { title: "Marketplace Karya" };
type Search = { search?: string; category?: string; page?: string };

export default async function Marketplace({ searchParams }: { searchParams: Promise<Search> }) {
  const query = await searchParams;
  const page = Math.max(1, Number.parseInt(query.page || "1", 10) || 1);
  const search = (query.search || "").slice(0, 100);
  const category = (query.category || "").slice(0, 100);
  const [response, categories] = await Promise.all([
    apiGet<Page<MarketplaceItem>>("marketplace", { page, per_page: 12, search, category }),
    apiGet<{ category: string; count: number }[]>("marketplace/categories")
  ]);
  const result = asPage(response);
  return <div className="shell listing-page"><div className="page-intro"><p className="eyebrow">KREAVANA / KARYA</p><h1>Karya yang <em>berbicara.</em></h1><p>Temukan karya kreatif dari talenta Indonesia.</p></div>
    <form className="search-bar" action="/marketplace-karya"><label htmlFor="search">Cari karya</label><input id="search" name="search" placeholder="Judul atau kata kunci" defaultValue={search} maxLength={100} /><button type="submit">Cari <span>↗</span></button></form>
    <div className="filter-row"><Link className={!category ? "active" : ""} href="/marketplace-karya">Semua karya</Link>{categories?.map((entry) => <Link key={entry.category} className={category === entry.category ? "active" : ""} href={`/marketplace-karya?${new URLSearchParams({ category: entry.category }).toString()}`}>{entry.category} <small>{entry.count}</small></Link>)}</div>
    <div className="results-label"><span>{result.total} karya ditemukan</span><span>Halaman {result.current_page}</span></div>
    {result.data.length ? <div className="card-grid listing-grid">{result.data.map((item) => <MarketplaceCard key={item.id} item={item} />)}</div> : <div className="empty-state">Belum ada karya yang sesuai dengan pencarian Anda.</div>}
    <Pagination pathname="/marketplace-karya" page={result.current_page} lastPage={result.last_page} params={{ search, category }} />
  </div>;
}
