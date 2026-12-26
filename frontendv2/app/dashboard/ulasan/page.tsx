import Link from "next/link";
import { applicant } from "../lamaran/server";
import { dateText, validId } from "../booking/model";
import { base, summarize } from "./model";
import { receivedPage } from "./server";
import s from "../booking/booking.module.css";
import ui from "./reviews.module.css";

export const metadata = { title: "Ulasan & reputasi" };
type Params = Record<string, string | string[] | undefined>;
export default async function Reviews({ searchParams }: { searchParams: Promise<Params> }) {
  const { owner, role } = await applicant(base);
  const params = await searchParams;
  const batch = Math.min(10000, Math.max(1, Math.floor(Number(params.batch)) || 1));
  const data = await receivedPage(owner, batch);
  const tabs = { semua: "Semua", opportunity: "Proyek", marketplace: "Marketplace" };
  const filter = typeof params.tab === "string" && Object.hasOwn(tabs, params.tab) ? params.tab : "semua";
  const stars = typeof params.stars === "string" && /^[1-5]$/.test(params.stars) ? Number(params.stars) : 0;
  const items = data?.items ?? [];
  const stats = summarize(items);
  const rows = items.filter(r => (filter === "semua" || r.source === filter) && (!stars || Math.round(Number(r.rating)) === stars));
  const pages = Math.max(1, Math.ceil(rows.length / 6));
  const page = Math.min(pages, Math.max(1, Math.floor(Number(params.page)) || 1));
  const href = (index = 1, tab = filter, rating = stars, group = batch) =>
    base + "?tab=" + tab + "&stars=" + rating + "&page=" + index + "&batch=" + group;
  const total = data?.pagination.total;
  return <div className={"dash-content " + s.scope}>
    <div className="dash-topline"><Link href="/dashboard">← DASHBOARD</Link><span>{role.label}</span></div>
    <header className={s.head}><div><span className="dash-eyebrow">{role.label}</span><h1>Ulasan &amp; reputasi</h1></div>
      <Link className="dash-primary-link" href={base + "/klien"}>Nilai klien ↗</Link></header>
    {!data ? <p role="alert">Ulasan belum dapat dimuat. <a href={href(page)}>Coba lagi</a></p> : <>
      {data.pagination.last_page > 1 && <nav className={s.pages} aria-label="Kelompok ulasan">
        {batch > 1 && <Link href={href(1, filter, stars, batch - 1)}>← Lebih baru</Link>}
        <span>Statistik dan filter untuk ulasan {(batch - 1) * 100 + 1}–{(batch - 1) * 100 + items.length} dari {total}</span>
        {batch < data.pagination.last_page && <Link href={href(1, filter, stars, batch + 1)}>Lebih lama →</Link>}
      </nav>}
      <section className={ui.summary} aria-label="Rating publik">
        <div className={ui.score}><span>Rata-rata rating</span>
          <strong>{stats.average === null ? "—" : stats.average.toLocaleString("id-ID", { minimumFractionDigits: 1, maximumFractionDigits: 2 })} <b>★</b></strong>
          <span>{stats.projects} proyek · {stats.marketplace} marketplace</span>
        </div>
        <div className={ui.chart}>{stats.stars.map((count, i) => ({ count, star: i + 1 })).reverse().map(({ count, star }) =>
          <Link prefetch={false} key={star} href={href(1, filter, stars === star ? 0 : star)}
            aria-current={stars === star ? "true" : undefined} aria-label={star + " bintang, " + count + " ulasan"}>
            <span>{star} ★</span><progress value={count} max={items.length || 1} /><span>{count}</span>
          </Link>)}</div>
        <div className={ui.punctual}><span>Tepat waktu</span><strong>{stats.onTime === null ? "—" : stats.onTime + "%"}</strong>
          <span>{stats.eligible ? "Dari " + stats.eligible + " penilaian waktu" : "Belum dinilai"}</span></div>
      </section>
      <nav className={s.tabs} aria-label="Sumber ulasan">
        {Object.entries(tabs).map(([key, title]) => <Link key={key} prefetch={false} aria-current={filter === key ? "page" : undefined}
          href={href(1, key)}>{title}</Link>)}
        {stars > 0 && <Link href={href(1, filter, 0)}>{stars} bintang ×</Link>}
      </nav>
      <section className={s.panel} aria-label="Ulasan diterima">
        {!rows.length && <p>{total ? "Tidak ada ulasan yang cocok." : "Belum ada ulasan yang dipublikasikan."}</p>}
        {rows.slice((page - 1) * 6, page * 6).map(r => <article key={r.source + r.id} className={ui.review}>
          <header><strong>{r.reviewer?.name || "Nama tidak tersedia"}</strong><b>★ {Number(r.rating).toLocaleString("id-ID")} / 5</b></header>
          <small>{dateText(r.created_at)} · {tabs[r.source]}{r.is_on_time == null ? "" : r.is_on_time ? " · Tepat waktu" : " · Terlambat"}</small>
          <p>{r.comment || "Tanpa komentar"}</p>
          {r.source === "opportunity" && validId(r.reference_id) &&
            <Link prefetch={false} href={base + "/" + r.reference_id}>Detail ulasan &amp; banding ↗</Link>}
        </article>)}
        {pages > 1 && <nav className={s.pages} aria-label="Halaman ulasan">
          {page > 1 && <Link href={href(page - 1)}>← Sebelumnya</Link>}
          <span>{page} / {pages}</span>
          {page < pages && <Link href={href(page + 1)}>Berikutnya →</Link>}
        </nav>}
      </section>
    </>}
  </div>;
}
