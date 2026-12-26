import Link from "next/link";
import { Pagination } from "@/components/pagination";
import { roleLabel } from "@/lib/dashboard-role";
import { root } from "./portfolio";
import { requirePortfolio, loadWorks } from "./server";
import { eventDate, gallery, type Query } from "./gallery";
import { Cover } from "./cover";
import styles from "./portfolio.module.css";

export const metadata = { title: "Portofolio saya" };

export default async function PortfolioPage({ searchParams }: { searchParams: Promise<Query> }) {
  const account = await requirePortfolio();
  const works = await loadWorks();
  const view = gallery(works ?? [], await searchParams);
  const { params, results, photos, categories } = view;
  return <div className={"dash-content " + styles.scope}>
    <div className="dash-topline"><Link href="/dashboard">← DASHBOARD</Link><span>{roleLabel(account)}</span></div>
    <header className={styles.header}>
      <div><span className="dash-eyebrow">Galeri karya</span><h1>Portofolio saya</h1>
        {works && <p>{works.length} karya · {photos} dengan foto · {categories.length} kategori</p>}</div>
      <Link className="dash-primary-link" href={root + "/tambah"}>+ Tambah karya</Link>
    </header>
    {!works ? <p role="alert">Portofolio gagal dimuat. <Link href={root}>Coba lagi</Link></p>
      : !works.length ? <section className={styles.empty}><h2>Belum ada karya</h2>
        <p>Tambahkan penampilan pertamamu beserta peran dan foto acara.</p></section>
      : <>
        <form key={JSON.stringify(params)} action={root} className={styles.filters} role="search">
          <label>Cari karya<input type="search" name="q" maxLength={100} placeholder="Judul, lokasi, deskripsi…" defaultValue={params.q} /></label>
          <label>Kategori<select name="category" defaultValue={params.category}>
            <option value="">Semua kategori</option>
            {categories.map(label => <option key={label}>{label}</option>)}
          </select></label>
          <label>Sampul<select name="cover" defaultValue={params.cover}>
            <option value="">Semua karya</option><option value="with">Dengan foto</option><option value="without">Tanpa foto</option>
          </select></label>
          <label>Urutkan<select name="sort" defaultValue={params.sort}>
            <option value="">Urutan portofolio</option><option value="recent">Acara terbaru</option><option value="title">Judul A–Z</option>
          </select></label>
          <button className="dash-primary-link">Terapkan</button>
        </form>
        <div className={styles.summary}><p>{results.length} karya ditemukan</p>
          {Object.values(params).some(Boolean) && <Link href={root}>Hapus filter</Link>}</div>
        {!results.length ? <section className={styles.empty}><h2>Tidak ada karya yang cocok</h2>
          <p>Coba kata kunci lain atau hapus filter.</p></section> :
          <div className={styles.gallery}>
            {view.items.map((work,i) => {
              const path = root + "/" + work.id;
              const href = path + view.suffix(view.start + i);
              return <article key={work.id}>
                <Link href={href} aria-label={"Lihat " + work.title}><Cover work={work} /></Link>
                <div className={styles.info}>
                  {work.category && <span className="dash-eyebrow">{work.category}</span>}
                  <h2>{work.title}</h2>
                  <p>{[work.location, eventDate(work.event_date)].filter(Boolean).join(" · ")}</p>
                  {work.verification_status === "verified" && <small>✓ Terverifikasi</small>}
                  <div className={styles.links}><Link href={href}>Lihat karya ↗</Link><Link href={path + "/edit"}>Edit karya</Link></div>
                </div>
              </article>;
            })}
          </div>}
        <Pagination pathname={root} page={view.page} lastPage={view.pages} params={params} />
      </>}
  </div>;
}
