import { MarketplaceCard } from "@/components/cards";
import { Pagination } from "@/components/pagination";
import { apiGet, asPage, MarketplaceItem, Page } from "@/lib/api";
import Link from "next/link";

export const metadata = { title: "Marketplace Karya" };
type Search = { search?: string; category?: string; sort?: string; page?: string };

export default async function Marketplace({ searchParams }: { searchParams: Promise<Search> }) {
  const query = await searchParams;
  const page = Math.max(1, Number.parseInt(query.page || "1", 10) || 1);
  const search = (query.search || "").slice(0, 100);
  const category = (query.category || "").slice(0, 100);
  const sort = ["latest", "popular", "rating", "price_low", "price_high"].includes(query.sort || "") ? query.sort! : "latest";
  const [response, categories, featured] = await Promise.all([
    apiGet<Page<MarketplaceItem>>("marketplace", { page, per_page: 12, search, category, sort }),
    apiGet<{ category: string; count: number }[]>("marketplace/categories"),
    page === 1 && !search && !category && sort === "latest" ? apiGet<MarketplaceItem[]>("marketplace/featured") : Promise.resolve(null)
  ]);
  const result = asPage(response);
  const featuredItems = Array.isArray(featured) ? featured.slice(0, 4) : [];
  const visibleItems = featuredItems.length ? result.data.filter((item) => !featuredItems.some((pick) => pick.id === item.id)) : result.data;
  const queryParams = (overrides: Record<string, string>) => `/marketplace-karya?${new URLSearchParams({ ...(search ? { search } : {}), ...(category ? { category } : {}), ...(sort !== "latest" ? { sort } : {}), ...overrides }).toString()}`;
  return <div className="catalog-page"><div className="shell listing-page"><div className="page-intro"><p className="eyebrow">MARKETPLACE KREAVANA</p><h1>Marketplace <span>karya.</span></h1><p>Temukan karya kreatif dari talenta Indonesia untuk ide dan kebutuhan Anda.</p></div>
    <form className="search-bar" action="/marketplace-karya"><label className="sr-only" htmlFor="search">Cari karya</label><span className="catalog-search-icon" aria-hidden="true">⌕</span><input id="search" name="search" placeholder="Cari karya, kreator, atau kategori..." defaultValue={search} maxLength={100} />{category && <input type="hidden" name="category" value={category} />}{sort !== "latest" && <input type="hidden" name="sort" value={sort} />}<button type="submit">Cari karya <span aria-hidden="true">↗</span></button></form>
    <nav className="filter-row" aria-label="Kategori karya"><Link className={!category ? "active" : ""} href={queryParams({ category: "" })}>Semua karya</Link>{categories?.map((entry) => <Link key={entry.category} className={category === entry.category ? "active" : ""} href={queryParams({ category: entry.category })}>{entry.category} <small>{entry.count}</small></Link>)}</nav>
    <div className="catalog-toolbar"><div className="results-label"><strong>{result.total}</strong> karya ditemukan</div><div className="sort-row" aria-label="Urutkan karya"><span>Urutkan:</span>{[["latest", "Terbaru"], ["popular", "Terpopuler"], ["rating", "Rating"], ["price_low", "Harga ↑"], ["price_high", "Harga ↓"]].map(([value, label]) => <Link key={value} className={sort === value ? "active" : ""} href={queryParams({ sort: value })}>{label}</Link>)}</div></div>
    {featuredItems.length > 0 && <section className="catalog-featured" aria-labelledby="featured-heading"><div className="catalog-section-heading"><div><p className="eyebrow">PILIHAN KREAVANA</p><h2 id="featured-heading">Karya unggulan</h2></div><span>{featuredItems.length} karya pilihan</span></div><div className="card-grid catalog-featured-grid">{featuredItems.map((item) => <MarketplaceCard key={item.id} item={item} />)}</div></section>}
    {(visibleItems.length > 0 || featuredItems.length === 0) && <><div className="catalog-section-heading catalog-all-heading"><div><p className="eyebrow">JELAJAHI KATALOG</p><h2>Semua karya</h2></div><span>Halaman {result.current_page} dari {result.last_page}</span></div>
    {visibleItems.length ? <div className="card-grid listing-grid">{visibleItems.map((item) => <MarketplaceCard key={item.id} item={item} />)}</div> : <div className="empty-state">Belum ada karya yang sesuai dengan pencarian Anda.</div>}</>}
    <Pagination pathname="/marketplace-karya" page={result.current_page} lastPage={result.last_page} params={{ search, category, sort }} />
  </div></div>;
}
