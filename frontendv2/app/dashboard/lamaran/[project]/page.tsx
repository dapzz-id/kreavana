import Link from "next/link";
import { notFound } from "next/navigation";
import { dateText, price } from "../../booking/model";
import { applicant, applications, loadProject } from "../server";
import { base, incoming, status } from "../model";
import { Respond } from "../forms";
import s from "../../booking/booking.module.css";

export const metadata = { title: "Detail lamaran" };

export default async function Detail({ params, searchParams }: {
  params: Promise<{ project: string }>; searchParams: Promise<{ id?: string }>;
}) {
  const { project } = await params;
  const path = base + "/" + project;
  const { owner, role } = await applicant(path);
  const p = await loadProject(project);
  if (!p || p.posted_by === owner) notFound();
  const entries = await applications(project, owner);
  if (!entries) return <div className="dash-content"><Link href={base}>← Lamaran saya</Link>
    <p role="alert">Lamaran tidak dapat dimuat. Coba lagi nanti.</p></div>;
  const { id } = await searchParams;
  const index = id ? entries.findIndex(a => a.id === id) : 0;
  const a = entries[index];
  if (!a) notFound();
  const fee = a.counter_offer_price;
  return <div className={"dash-content " + s.scope}>
    <div className="dash-topline"><Link href={base}>← LAMARAN SAYA</Link><span>{role.label}</span></div>
    <header className={s.head}><div><span className="dash-eyebrow">DETAIL LAMARAN</span><h1>{p.title}</h1>
      <p>{[p.poster?.name, p.location].filter(Boolean).join(" · ")}</p></div>
      <Link className="dash-primary-link" href={"/peluang-proyek/" + project}>Lihat proyek ↗</Link></header>
    {entries.length > 1 && <nav className={s.pages} aria-label="Lamaran pada proyek ini">
      {index > 0 && <Link href={path + "?id=" + entries[index - 1].id}>← Sebelumnya</Link>}
      <span>{index + 1} / {entries.length}</span>
      {index + 1 < entries.length && <Link href={path + "?id=" + entries[index + 1].id}>Berikutnya →</Link>}
    </nav>}
    <div className={s.layout}>
      <section className={s.panel}>
        <h2>Lamaranmu</h2>
        <dl><dt>Posisi</dt><dd>{a.sub_role_slug.replaceAll("_", " ")}</dd>
          <dt>Dikirim</dt><dd>{dateText(a.created_at)}</dd>
          <dt>Tarif awal</dt><dd>{a.bid_price ? price(String(a.bid_price)) : "Sesuai anggaran"}</dd>
          <dt>Status</dt><dd>{status(a)}</dd></dl>
        <h2>Pesan lamaran</h2><p>{a.pitch_message}</p>
        {a.questions_notes && <><h2>Catatan untuk klien</h2><p>{a.questions_notes}</p></>}
        {a.rejection_reason && <><h2>Alasan penolakan</h2><p>{a.rejection_reason}</p></>}
      </section>
      <aside className={s.panel}>
        {a.status === "approved" ? <>
          <span className="dash-eyebrow">LAMARAN DISETUJUI</span>
          {!!a.agreed_price && <strong className={s.amount}>{price(String(a.agreed_price))}</strong>}
          <p><Link href="/dashboard/booking">Buka booking &amp; kontrak ↗</Link></p>
        </> : fee ? <>
          <span className="dash-eyebrow">{a.counter_offer_by === "creator" ? "TAWARAN BALIKMU" : "TAWARAN KLIEN"}</span>
          <strong className={s.amount}>{price(String(fee))}</strong>
          <span className={s.badge} data-stage={incoming(a) ? "masuk" : undefined}>{status(a)}</span>
          {a.counter_offer_notes && <p>{a.counter_offer_notes}</p>}
          {incoming(a) && (p.status === "open"
            ? <Respond key={a.id + fee + a.counter_offer_notes} project={project} id={a.id} amount={fee} notes={a.counter_offer_notes ?? ""} />
            : <p>Proyek sudah ditutup.</p>)}
        </> : <><h2>Penawaran</h2><p>Belum ada tawaran dari klien.</p></>}
      </aside>
    </div>
  </div>;
}
