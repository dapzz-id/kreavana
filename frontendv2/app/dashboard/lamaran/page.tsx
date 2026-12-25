import Link from "next/link";
import { accountGet } from "@/lib/auth-server";
import { dateText, price, validId } from "../booking/model";
import { todayWib } from "../kalender/calendar";
import { applicant, applications } from "./server";
import { base, incoming, openFor, positions, status, type Project } from "./model";
import s from "../booking/booking.module.css";

export const metadata = { title: "Lamaran & penawaran" };

type Params = Record<string, string | string[] | undefined>;
export default async function ApplicationsPage({ searchParams }: { searchParams: Promise<Params> }) {
  const { owner, role } = await applicant();
  const params = await searchParams;
  const discover = params.tab === "proyek";
  const query = typeof params.q === "string" ? params.q.trim().slice(0, 100) : "";
  const batch = Math.min(20, Math.max(1, Math.floor(Number(params.batch)) || 1));
  const limit = batch * 50;
  const filters = new URLSearchParams({ limit: String(limit + 1) });
  if (discover) {
    filters.set("type", "project");
    for (const slug of role.slugs) filters.append("sub_roles[]", slug);
  }
  const data = await accountGet<Project[]>((discover ? "opportunities?" : "opportunities/my?") + filters);
  const today = todayWib();
  const projects = Array.isArray(data) ? data.slice(0, limit).filter(p =>
    validId(p?.id) && p.posted_by !== owner &&
    (discover ? openFor(p, owner, today) && p.has_applied === false && positions(p, role.slugs).length : p.has_applied === true)
    && [p.title, p.poster?.name, p.location].some(value => value?.toLowerCase().includes(query.toLowerCase()))) : null;
  const pages = Math.max(1, Math.ceil((projects?.length ?? 0) / 6));
  const page = Math.min(pages, Math.max(1, Math.floor(Number(params.page)) || 1));
  // Only fetch applicant details for projects visible on this page.
  const rows = await Promise.all((projects ?? []).slice((page - 1) * 6, page * 6).map(async p => {
    const entries = discover ? null : await applications(p.id, owner);
    const a = entries?.find(incoming) ?? entries?.[0];
    const fee = a?.counter_offer_price ?? a?.bid_price;
    return <Link className={s.row} prefetch={false} key={p.id}
      href={base + "/" + p.id + (discover ? "/ajukan" : a ? "?id=" + a.id : "")}>
      <div><strong>{p.title}</strong><small>{[p.poster?.name, p.location].filter(Boolean).join(" · ")}</small></div>
      <div>{discover ? "Batas lamaran" : "Dikirim"}<small>{dateText(discover ? p.deadline : a?.created_at)}</small></div>
      <div><strong>{discover ? p.budget_range : fee ? price(String(fee)) : "—"}</strong>
        <span className={s.badge} data-stage={a && incoming(a) ? "masuk" : a?.status === "approved" ? "aktif" : undefined}>
          {discover ? "Lamar proyek" : a ? status(a) : "Detail belum dimuat"}
        </span>
      </div><b aria-hidden="true">↗</b>
    </Link>;
  }));
  function href(index: number, count = batch) {
    return base + "?" + new URLSearchParams({ tab: discover ? "proyek" : "saya", page: String(index), q: query, batch: String(count) });
  }
  return <div className={"dash-content " + s.scope}>
    <div className="dash-topline"><Link href="/dashboard">← DASHBOARD</Link><span>{role.label}</span></div>
    <header className={s.head}><div><span className="dash-eyebrow">{role.label}</span>
      <h1>Lamaran &amp; penawaran</h1></div>
      <Link className="dash-primary-link" href="/dashboard/kalender">Cek jadwal ↗</Link>
    </header>
    <nav className={s.tabs} aria-label="Lamaran dan proyek">
      <Link href={base} aria-current={!discover ? "page" : undefined}>Lamaran saya</Link>
      <Link href={base + "?tab=proyek"} aria-current={discover ? "page" : undefined}>Cari proyek</Link>
    </nav>
    <form className={s.search} action={base} key={query + discover}>
      <input type="hidden" name="tab" value={discover ? "proyek" : "saya"} />
      <input name="q" maxLength={100} defaultValue={query} placeholder="Judul, klien, atau lokasi" aria-label="Cari proyek" />
      <input type="hidden" name="batch" value={batch} />
      <button>Cari</button>
      {query && <Link href={discover ? base + "?tab=proyek" : base}>Reset</Link>}
    </form>
    <p>{discover ? role.heading : "Pilih proyek untuk melihat pesan lamaran dan menanggapi penawaran."}</p>
    <section className={s.panel} aria-label="Daftar proyek">
      {!projects ? <p role="alert">Data gagal dimuat. <a href={href(page)}>Coba lagi</a></p> :
        rows.length ? rows : <p>{query ? "Tidak ada hasil yang cocok." : discover ? "Belum ada proyek yang sesuai." :
          <>Belum ada lamaran. <Link href={base + "?tab=proyek"}>Cari proyek ↗</Link></>}</p>}
      {pages > 1 && <nav className={s.pages} aria-label="Halaman proyek">
        {page > 1 && <Link prefetch={false} href={href(page - 1)}>← Sebelumnya</Link>}
        <span>{page} / {pages}</span>
        {page < pages && <Link prefetch={false} href={href(page + 1)}>Berikutnya →</Link>}
      </nav>}
    </section>
    {Array.isArray(data) && data.length > limit && <p>Pencarian mencakup {limit} proyek terbaru.
      {batch < 20 && <Link prefetch={false} href={href(page, batch + 1)}> Muat lebih banyak ↓</Link>}</p>}
  </div>;
}
