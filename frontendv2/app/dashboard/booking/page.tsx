import Link from "next/link";
import { accountGet } from "@/lib/auth-server";
import { requireProfessional } from "../_professional/server";
import { validDate } from "../kalender/calendar";
import { base, filters, group, label, matches, owns, period, price, type Contract } from "./model";
import s from "./booking.module.css";

export const metadata = { title: "Booking & kontrak" };
type Params = Record<string, string | string[] | undefined>;

export default async function Bookings({ searchParams }: { searchParams: Promise<Params> }) {
  const { id, role } = await requireProfessional(base);
  const params = await searchParams;
  const query = typeof params.q === "string" ? params.q.trim().slice(0, 100) : "";
  const date = validDate(params.tanggal) ? params.tanggal : "";
  const filter = typeof params.status === "string" && Object.hasOwn(filters, params.status) ? params.status : "semua";
  const batch = Math.min(20, Math.max(1, Math.floor(Number(params.batch)) || 1));
  const limit = batch * 50;
  const data = await accountGet<Contract[]>("contracts?limit=" + (limit + 1));
  const rows = Array.isArray(data) ? data.slice(0, limit).filter(c => owns(c, id) && matches(c, filter, query, date)) : null;
  const pages = Math.max(1, Math.ceil((rows?.length ?? 0) / 8));
  const page = Math.min(pages, Math.max(1, Math.floor(Number(params.page)) || 1));
  function href(status = filter, index = 1, count = batch) {
    return base + "?" + new URLSearchParams({ status, page: String(index), batch: String(count), q: query, tanggal: date });
  }
  return <div className={"dash-content " + s.scope}>
    <div className="dash-topline"><Link href="/dashboard">← DASHBOARD</Link><span>{role.label}</span></div>
    <header className={s.head}>
      <div><span className="dash-eyebrow">{role.label}</span><h1>Booking &amp; kontrak</h1></div>
      <Link className="dash-primary-link" href="/dashboard/kalender">Lihat kalender ↗</Link>
    </header>
    <form className={s.search} action={base}>
      <input type="hidden" name="status" value={filter} />
      <input type="hidden" name="batch" value={batch} />
      <input name="q" aria-label="Cari booking" maxLength={100} placeholder="Judul, klien, atau nomor kontrak" defaultValue={query} />
      <input type="date" aria-label="Tanggal pekerjaan" name="tanggal" defaultValue={date} />
      <button>Terapkan</button>
      {(date || query || filter !== "semua") && <Link href={base}>Reset</Link>}
    </form>
    <nav className={s.tabs} aria-label="Status kontrak">
      {Object.entries(filters).map(([key, title]) => <Link key={key} prefetch={false} href={href(key)}
        aria-current={key === filter ? "page" : undefined}>{title}</Link>)}
    </nav>
    <section className={s.panel} aria-label="Daftar booking">
      {!rows ? <p role="alert">Booking gagal dimuat. <a href={href()}>Coba lagi</a></p> :
        !rows.length ? <p>Belum ada booking yang sesuai.</p> :
        rows.slice((page - 1) * 8, page * 8).map(c =>
          <Link className={s.row} href={base + "/" + c.id} key={c.id} prefetch={false}>
            <div><strong>{c.title}</strong><small>{[c.client?.name, c.contract_number].filter(Boolean).join(" · ")}</small></div>
            <div>{period(c)}<small>{label(c.work_status)}</small></div>
            <div><strong>{price(c.agreed_price)}</strong><span className={s.badge} data-stage={group(c)}>{label(c.contract_status)}</span></div>
            <b aria-hidden="true">↗</b>
          </Link>)}
      {pages > 1 && <nav className={s.pages} aria-label="Halaman booking">
        {page > 1 && <Link href={href(filter, page - 1)}>← Sebelumnya</Link>}
        <span>{page} / {pages}</span>
        {page < pages && <Link href={href(filter, page + 1)}>Berikutnya →</Link>}
      </nav>}
    </section>
    {Array.isArray(data) && data.length > limit && <p>Filter diterapkan pada {limit} kontrak terbaru akun.
      {batch < 20 && <Link href={href(filter, page, batch + 1)}> Muat riwayat lebih lama ↓</Link>}</p>}
  </div>;
}
