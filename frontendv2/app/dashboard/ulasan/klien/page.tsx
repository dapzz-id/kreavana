import Link from "next/link";
import { accountGet } from "@/lib/auth-server";
import { applicant, applications } from "../../lamaran/server";
import type { Project } from "../../lamaran/model";
import { validId } from "../../booking/model";
import { base, pair, type ProjectReview } from "../model";
import s from "../../booking/booking.module.css";

export const metadata = { title: "Ulasan untuk klien" };

export default async function Clients({ searchParams }: { searchParams: Promise<{ page?: string; batch?: string }> }) {
  const path = base + "/klien";
  const { owner, role } = await applicant(path);
  const params = await searchParams;
  const batch = Math.min(20, Math.max(1, Math.floor(Number(params.batch)) || 1));
  const limit = batch * 50;
  const data = await accountGet<Project[]>("opportunities/my?limit=" + (limit + 1));
  const projects = Array.isArray(data) ? data.slice(0, limit).filter(p => validId(p.id) && validId(p.posted_by)
    && p.posted_by !== owner && p.has_applied && ["completed", "closed"].includes(p.status)) : null;
  const pages = Math.max(1, Math.ceil((projects?.length ?? 0) / 5));
  const page = Math.min(pages, Math.max(1, Math.floor(Number(params.page)) || 1));
  const href = (index: number, count = batch) => path + "?page=" + index + "&batch=" + count;
  const rows = await Promise.all((projects ?? []).slice((page - 1) * 5, page * 5).map(async p => {
    const entries = await applications(p.id, owner);
    if (entries && !entries.some(a => a.status === "approved")) return null;
    const reviews = entries ? await accountGet<ProjectReview[]>("opportunities/" + p.id + "/reviews") : null;
    if (!Array.isArray(reviews)) return <p key={p.id}>{p.title} · Status belum dapat dimuat.</p>;
    const { sent } = pair(reviews, p.id, owner, p.posted_by);
    return <Link className={s.row} prefetch={false} key={p.id} href={base + "/" + p.id + (sent ? "" : "/nilai")}>
      <div><strong>{p.title}</strong><small>{p.poster?.name}</small></div>
      <div>{p.status === "closed" ? "Ditutup" : "Selesai"}</div>
      <div>{sent ? "★ " + Number(sent.rating) + " · Terkirim" : "Nilai klien"}</div><b>↗</b>
    </Link>;
  }));
  return <div className={"dash-content " + s.scope}>
    <div className="dash-topline"><Link href={base}>← ULASAN &amp; REPUTASI</Link><span>{role.label}</span></div>
    <header className={s.head}><div><h1>Ulasan untuk klien</h1>
      <p>Kamu bisa menilai pemilik proyek setelah lamaran disetujui dan proyek ditutup atau selesai.</p></div></header>
    <section className={s.panel} aria-label="Proyek klien">
      {!projects ? <p role="alert">Gagal memuat proyek. <a href={href(page)}>Coba lagi</a></p> :
        rows.some(Boolean) ? rows : <p>Tidak ada proyek yang memenuhi syarat di halaman ini.</p>}
      {pages > 1 && <nav className={s.pages} aria-label="Halaman proyek">
        {page > 1 && <Link prefetch={false} href={href(page - 1)}>← Sebelumnya</Link>}
        <span>{page} / {pages}</span>
        {page < pages && <Link prefetch={false} href={href(page + 1)}>Berikutnya →</Link>}
      </nav>}
    </section>
    {Array.isArray(data) && data.length > limit && <p>Menelusuri {limit} proyek terbaru.
      {batch < 20 && <Link prefetch={false} href={href(page, batch + 1)}> Muat lebih banyak ↓</Link>}</p>}
  </div>;
}
