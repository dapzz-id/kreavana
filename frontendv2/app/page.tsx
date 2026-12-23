import Image from "next/image";
import Link from "next/link";
import { apiGet, apiGetEnvelope, asPage, assetUrl, Creator, MarketplaceItem, Opportunity, Page, rupiah } from "@/lib/api";

function dateParts(value: string) {
  const date = new Date(`${value}T00:00:00`);
  if (Number.isNaN(date.getTime())) return null;
  return {
    day: new Intl.DateTimeFormat("id-ID", { day: "2-digit" }).format(date),
    month: new Intl.DateTimeFormat("id-ID", { month: "short" }).format(date).toUpperCase(),
  };
}

function OpportunityPreview({ item, index }: { item: Opportunity; index: number }) {
  const image = assetUrl(item.banner_url || item.poster_url);
  return <Link className="portal-card" href={`/peluang-proyek/${encodeURIComponent(String(item.id))}`}>
    <div className={`portal-card-art portal-card-art-${index % 4}`}>
      {image ? <Image unoptimized src={image} alt="" width={480} height={300} /> : <span className="portal-card-monogram" aria-hidden="true">{item.title.slice(0, 1).toUpperCase()}</span>}
      <span className="portal-card-tag">{item.type === "location" ? "LOKASI" : "PROYEK"}</span>
    </div>
    <div className="portal-card-content"><h3>{item.title}</h3><p>{item.location || "Lokasi belum tersedia"}</p><small>{item.budget_range || "Lihat detail peluang"}</small></div>
  </Link>;
}

function WorkPreview({ item }: { item: MarketplaceItem }) {
  const image = assetUrl(item.image_url || item.media?.[0]?.file_path);
  return <Link className="portal-card" href={`/marketplace-karya/${encodeURIComponent(String(item.id))}`}>
    <div className="portal-card-art portal-card-art-work">
      {image ? <Image unoptimized src={image} alt="" width={480} height={300} /> : <span className="portal-card-monogram" aria-hidden="true">{item.title.slice(0, 1).toUpperCase()}</span>}
      <span className="portal-card-tag portal-card-tag-work">{item.category || "KARYA"}</span>
    </div>
    <div className="portal-card-content"><h3>{item.title}</h3><p>{item.user?.name || "Kreator Kreavana"}</p><small>{item.type === "free" ? "Gratis" : rupiah(item.price) || "Lihat detail karya"}</small></div>
  </Link>;
}

export default async function Home() {
  const [creatorResponse, worksResponse, opportunities, categories] = await Promise.all([
    apiGetEnvelope<Creator[]>("creators/recommendations", { per_page: 1, page: 1 }),
    apiGet<Page<MarketplaceItem>>("marketplace", { per_page: 3, page: 1 }),
    apiGet<Opportunity[]>("opportunities", { limit: 50 }),
    apiGet<{ category: string; count: number }[]>("marketplace/categories"),
  ]);
  const worksPage = asPage(worksResponse);
  const projects = opportunities ?? [];
  const previewProjects = [
    ...projects.filter((item) => item.type === "project").slice(0, 1),
    ...projects.filter((item) => item.type === "location").slice(0, 1),
  ];
  const agenda = projects
    .filter((item) => item.event_start_date || item.event_date)
    .map((item) => ({ item, date: item.event_start_date || item.event_date || "" }))
    .filter(({ date }) => dateParts(date) !== null && new Date(`${date}T00:00:00`) >= new Date(new Date().toDateString()))
    .sort((a, b) => a.date.localeCompare(b.date))
    .slice(0, 3);

  return <>
    <section className="portal-hero">
      <div className="shell portal-hero-grid">
        <div className="portal-hero-copy">
          <p className="portal-overline"><span className="portal-overline-mark" /> EKOSISTEM PELUANG INDUSTRI KREATIF</p>
          <h1>Temukan peluang terbaik, <span>bukan sekadar banyak peluang.</span></h1>
          <p className="portal-hero-description">Satu ruang untuk menemukan kreator, proyek, dan karya yang sejalan dengan tujuan Anda. Mulai dari ide pertama hingga kolaborasi berikutnya.</p>
          <div className="portal-hero-actions"><Link href="/peluang-proyek" className="portal-primary-action">Jelajahi peluang <span>↗</span></Link><Link href="/kreator" className="portal-secondary-action">Temukan kreator <span>→</span></Link></div>
        </div>
        <div className="portal-hero-image"><Image src="/hero-creators.png" alt="Tiga profesional kreatif Indonesia dengan latar pesisir, kota, dan studio" width={1536} height={1024} priority /><div className="portal-image-note"><span>RUANG KREATIF INDONESIA</span><strong>Lebih kreatif.<br/>Lebih berdampak.</strong></div></div>
      </div>
      <div className="shell portal-search-wrap"><form className="portal-search" action="/peluang-proyek"><span className="portal-search-icon" aria-hidden="true">⌕</span><label className="sr-only" htmlFor="portal-search-field">Cari peluang kreatif</label><input id="portal-search-field" name="search" placeholder="Cari lokasi, proyek, atau kata kunci peluang..." maxLength={100} /><button type="submit" aria-label="Cari peluang">Cari <span>↗</span></button></form>
        <div className="portal-popular"><span>Kategori karya:</span>{categories?.slice(0, 7).map((category) => <Link key={category.category} href={`/marketplace-karya?${new URLSearchParams({ category: category.category }).toString()}`}>{category.category}</Link>)}{!categories?.length && <span className="portal-muted">Belum ada kategori tersedia</span>}</div>
      </div>
    </section>

    <section className="portal-discovery shell">
      <div className="portal-main-panel"><div className="portal-panel-heading"><div><span className="portal-section-glyph" aria-hidden="true">✳</span><div><p className="eyebrow">PILIHAN TERBARU</p><h2>Rekomendasi untuk dijelajahi</h2></div></div><Link href="/peluang-proyek">Lihat semua <span>↗</span></Link></div>
        {previewProjects.length || worksPage.data.length ? <div className="portal-card-grid">{previewProjects.map((item, index) => <OpportunityPreview key={item.id} item={item} index={index} />)}{worksPage.data.map((item) => <WorkPreview key={item.id} item={item} />)}</div> : <div className="portal-empty">Belum ada peluang atau karya yang tersedia saat ini.</div>}
      </div>
      <aside className="portal-agenda"><div className="portal-panel-heading"><div><span className="portal-agenda-glyph" aria-hidden="true">▦</span><div><p className="eyebrow">JADWAL MENDATANG</p><h2>Agenda proyek</h2></div></div></div>
        {agenda.length ? <div className="portal-agenda-list">{agenda.map(({ item, date }) => { const parsed = dateParts(date); return <Link href={`/peluang-proyek/${encodeURIComponent(String(item.id))}`} className="portal-agenda-item" key={item.id}><span className="portal-date"><strong>{parsed?.day}</strong><small>{parsed?.month}</small></span><span className="portal-agenda-copy"><strong>{item.title}</strong><small>{item.location || "Lokasi belum tersedia"}</small></span><span className="portal-agenda-arrow">↗</span></Link>; })}</div> : <div className="portal-empty portal-agenda-empty">Belum ada agenda proyek mendatang.</div>}
        <Link className="portal-agenda-link" href="/peluang-proyek">Lihat peluang proyek <span>→</span></Link>
      </aside>
    </section>

    <section className="portal-explore shell"><div className="portal-explore-title"><span className="portal-explore-symbol" aria-hidden="true">✣</span><div><p className="eyebrow">TEMUKAN JALAN ANDA</p><h2>Jelajahi ekosistem Kreavana</h2><p>Pintu masuk menuju orang, proyek, dan karya yang tepat.</p></div></div><div className="portal-shortcuts"><Link href="/peluang-proyek?type=location"><span className="shortcut-icon shortcut-blue">⌖</span><strong>Peluang lokasi</strong><small>Temukan lokasi untuk berkarya</small></Link><Link href="/peluang-proyek?type=project"><span className="shortcut-icon shortcut-violet">↗</span><strong>Peluang proyek</strong><small>Temukan proyek sesuai keahlian</small></Link><Link href="/kreator"><span className="shortcut-icon shortcut-pink">✳</span><strong>Kreator & talenta</strong><small>Kenali talenta kreatif</small></Link><Link href="/marketplace-karya"><span className="shortcut-icon shortcut-orange">◇</span><strong>Marketplace karya</strong><small>Jelajahi karya orisinal</small></Link></div></section>

    <section className="portal-closing"><div className="shell portal-closing-inner"><div><p className="eyebrow">BERSAMA, MEMBANGUN INDUSTRI KREATIF INDONESIA</p><h2>Kreativitas hari ini,<br/><em>masa depan Indonesia.</em></h2></div><div className="portal-metrics"><div><strong>{creatorResponse?.meta?.total ?? "—"}</strong><span>Kreator tersedia</span></div><div><strong>{worksPage.total}</strong><span>Karya tersedia</span></div><div><strong>{projects.length}</strong><span>Peluang ditampilkan</span></div></div><Link className="portal-primary-action" href="/peluang-proyek">Jelajahi peluang <span>↗</span></Link></div></section>
  </>;
}
