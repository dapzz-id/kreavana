import { CreatorCard } from "@/components/cards";
import { Pagination } from "@/components/pagination";
import { apiGet, apiGetEnvelope, Creator } from "@/lib/api";
import Link from "next/link";
import { requireAccount } from "@/lib/auth-server";

export const metadata = { title: "Temukan Kreator" };

export default async function Creators({ searchParams }: { searchParams: Promise<{ page?: string; category?: string }> }) {
  const query = await searchParams;
  const page = Math.max(1, Number.parseInt(query.page || "1", 10) || 1);
  const category = (query.category || "").slice(0, 100);
  const destination = `/kreator${category ? `?${new URLSearchParams({ category })}` : ""}`;
  await requireAccount(destination);
  const [response, categories] = await Promise.all([
    apiGetEnvelope<Creator[]>("creators/recommendations", { page, per_page: 12, category }),
    apiGet<unknown>("creators/recommendations/categories")
  ]);
  const items = response?.data ?? [];
  const meta = response?.meta ?? { current_page: 1, last_page: 1, total: 0 };
  const categoryValues = Array.isArray(categories) ? categories.filter((item): item is string => typeof item === "string") : [];
  return <div className="catalog-page"><div className="shell listing-page"><div className="page-intro"><p className="eyebrow">KREATOR KREAVANA</p><h1>Temukan <span>kreator.</span></h1><p>Kenali talenta kreatif Indonesia dan temukan rekan kolaborasi yang tepat.</p></div>
    <nav className="filter-row" aria-label="Kategori kreator"><Link className={!category ? "active" : ""} href="/kreator">Semua kreator</Link>{categoryValues.map((name) => <Link key={name} className={category === name ? "active" : ""} href={`/kreator?${new URLSearchParams({ category: name }).toString()}`}>{name.replaceAll("_", " ")}</Link>)}</nav>
    <div className="catalog-toolbar"><div className="results-label"><strong>{meta.total}</strong> kreator ditemukan</div><span className="catalog-page-count">Halaman {meta.current_page}</span></div>
    {items.length ? <div className="card-grid listing-grid">{items.map((creator) => <CreatorCard key={creator.id} creator={creator} />)}</div> : <div className="empty-state">Belum ada kreator untuk kategori ini.</div>}
    <Pagination pathname="/kreator" page={meta.current_page ?? 1} lastPage={meta.last_page ?? 1} params={{ category }} />
  </div></div>;
}
