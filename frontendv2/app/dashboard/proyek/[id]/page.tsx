import Link from "next/link";
import { dateText, label, period } from "../../booking/model";
import { active, base, permitted, safeUrl } from "../model";
import { load } from "../server";
import s from "../../booking/booking.module.css";
import ui from "../project.module.css";

export const metadata = { title: "Detail proyek" };
export default async function Detail({ params, searchParams }: {
  params: Promise<{ id: string }>; searchParams: Promise<{ page?: string }>;
}) {
  const { id } = await params;
  const { c, a, role } = await load(id);
  const path = base + "/" + id;
  const progress = a?.worker_progress ?? c.worker_progress;
  const results = a?.submitted_deliverables ?? c.deliverables;
  const history = Array.isArray(results) ? [...results].reverse() : [];
  const pages = Math.max(1, Math.ceil(history.length / 5));
  const page = Math.min(pages, Math.max(1, Math.floor(Number((await searchParams).page)) || 1));
  const revision = a?.revision_notes || c.revision_notes;
  return <div className={"dash-content " + s.scope}>
    <div className="dash-topline"><Link href={base}>← PROYEK BERJALAN</Link><span>{role.label}</span></div>
    <header className={s.head}><div><span className="dash-eyebrow">{c.contract_number || role.label}</span>
      <h1>{c.title}</h1><p>{c.client?.name}</p></div></header>
    <div className={s.layout}>
      <section className={s.panel}>
        <h2>Rincian pekerjaan</h2><p>{c.description}</p>
        <dl><dt>Periode</dt><dd>{period(c)}</dd><dt>Tenggat</dt><dd>{dateText(c.deadline)}</dd></dl>
        {revision && <div className={ui.revision}><strong>Catatan revisi</strong><p>{revision}</p></div>}
        <h2>Riwayat hasil &amp; revisi</h2>
        {!history.length && <p>Belum ada hasil atau revisi tercatat.</p>}
        {history.slice((page - 1) * 5, page * 5).map(item => {
          const url = safeUrl(item.url);
          return <article key={item.id} className={ui.entry}>
            <strong>{item.title}</strong><p>{[item.uploaded_by, dateText(item.uploaded_at)].filter(Boolean).join(" · ")}</p>
            {item.notes && <p>{item.notes}</p>}
            {url ? <a href={url} rel="noopener noreferrer" target="_blank">Buka hasil ↗</a> :
              item.url && <small>Tautan tidak tersedia melalui HTTPS.</small>}
          </article>;
        })}
        {pages > 1 && <nav className={s.pages} aria-label="Riwayat">
          {page > 1 && <Link href={path + "?page=" + (page - 1)}>← Lebih baru</Link>}
          <span>{page} / {pages}</span>
          {page < pages && <Link href={path + "?page=" + (page + 1)}>Lebih lama →</Link>}
        </nav>}
      </section>
      <aside className={s.panel}>
        <span className="dash-eyebrow">PROGRES PEKERJAAN</span>
        <strong className={s.amount}>{progress == null ? "—" : progress + "%"}</strong>
        {progress != null && <progress className={ui.bar} aria-label="Progres" max={100} value={progress} />}
        <p>{label(c.contract_status)} · {label(c.work_status)}</p>
        {active(c) && !a && <p>{c.opportunity_id ? "Lamaran yang disetujui belum dapat dipastikan." : "Kontrak langsung dapat diajukan untuk ditinjau melalui halaman booking."}</p>}
        {active(c) && c.work_status === "scheduled" && <p>Konfirmasi jadwal melalui booking untuk mulai bekerja.</p>}
        <div className={ui.links}>
          {permitted(c, a, "progres") && <Link className="dash-primary-link" href={path + "/progres"}>Perbarui progres ↗</Link>}
          {permitted(c, a, "kirim") && <Link className="dash-primary-link" href={path + "/kirim"}>Kirim hasil kerja ↗</Link>}
          {a && c.opportunity_id && <Link href={"/dashboard/ulasan/" + c.opportunity_id}>Ulasan proyek ↗</Link>}
          <Link href={"/dashboard/booking/" + id}>Buka booking &amp; kontrak ↗</Link>
        </div>
      </aside>
    </div>
  </div>;
}
