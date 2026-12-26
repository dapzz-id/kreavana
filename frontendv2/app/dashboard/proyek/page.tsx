import Link from "next/link";
import { accountGet } from "@/lib/auth-server";
import { applicant } from "../lamaran/server";
import { dateText, label, owns } from "../booking/model";
import { active, base, type Project } from "./model";
import s from "../booking/booking.module.css";
import ui from "./project.module.css";

export const metadata = { title: "Proyek berjalan" };
export default async function Projects({ searchParams }: { searchParams: Promise<Record<string, string>> }) {
  const { owner, role } = await applicant();
  const params = await searchParams;
  const tabs = { semua: "Semua", scheduled: "Terjadwal", in_progress: "Berjalan", review: "Ditinjau", revision: "Revisi" };
  const tab = typeof params.tab === "string" && Object.hasOwn(tabs, params.tab) ? params.tab : "semua";
  const batch = Math.min(20, Math.max(1, Math.floor(Number(params.batch)) || 1));
  const limit = batch * 50;
  const data = await accountGet<Project[]>("contracts?limit=" + (limit + 1));
  const rows = Array.isArray(data) ? data.slice(0, limit).filter(c => owns(c, owner) && active(c)
    && (tab === "semua" || c.work_status === tab)) : null;
  const pages = Math.max(1, Math.ceil((rows?.length ?? 0) / 8));
  const page = Math.min(pages, Math.max(1, Math.floor(Number(params.page)) || 1));
  const href = (index: number, filter = tab, count = batch) => base + "?tab=" + filter + "&page=" + index + "&batch=" + count;
  return <div className={"dash-content " + s.scope}>
    <div className="dash-topline"><Link href="/dashboard">← DASHBOARD</Link><span>{role.label}</span></div>
    <header className={s.head}><div><span className="dash-eyebrow">{role.label}</span><h1>Proyek berjalan</h1></div>
      <Link className="dash-primary-link" href="/dashboard/booking">Semua kontrak ↗</Link></header>
    <nav className={s.tabs} aria-label="Status pekerjaan">
      {Object.entries(tabs).map(([key, name]) => <Link key={key} prefetch={false} href={href(1, key)}
        aria-current={tab === key ? "page" : undefined}>{name}</Link>)}
    </nav>
    <section className={s.panel} aria-label="Daftar proyek">
      {!rows ? <p role="alert">Gagal memuat proyek. <a href={href(page)}>Coba lagi</a></p> :
        !rows.length ? <p>Belum ada proyek dengan status ini.</p> :
        rows.slice((page - 1) * 8, page * 8).map(c =>
          <Link key={c.id} prefetch={false} className={s.row} href={base + "/" + c.id}>
            <div><strong>{c.title}</strong><small>{c.client?.name}</small></div>
            <div>Tenggat<small>{dateText(c.deadline)}</small></div>
            <div><span className={s.badge} data-stage={c.work_status === "revision" ? "kendala" : "aktif"}>{label(c.work_status)}</span>
              {c.worker_progress != null && <small>{c.worker_progress}%<progress className={ui.bar} max={100} value={c.worker_progress} aria-label="Progres" /></small>}</div>
            <b aria-hidden="true">↗</b>
          </Link>)}
      {pages > 1 && <nav className={s.pages} aria-label="Halaman proyek">
        {page > 1 && <Link href={href(page - 1)}>← Sebelumnya</Link>}
        <span>{page} / {pages}</span>
        {page < pages && <Link href={href(page + 1)}>Berikutnya →</Link>}
      </nav>}
    </section>
    {Array.isArray(data) && data.length > limit && <p>Filter mencakup {limit} kontrak terbaru.
      {batch < 20 && <Link prefetch={false} href={href(page, tab, batch + 1)}> Muat lebih banyak ↓</Link>}</p>}
  </div>;
}
