import Link from "next/link";
import { notFound, redirect } from "next/navigation";
import { dateText } from "../../../booking/model";
import { todayWib } from "../../../kalender/calendar";
import { applicant, loadProject } from "../../server";
import { base, openFor, positions } from "../../model";
import { ApplyForm } from "../../forms";
import s from "../../../booking/booking.module.css";

export const metadata = { title: "Ajukan lamaran" };

export default async function Apply({ params }: { params: Promise<{ project: string }> }) {
  const { project } = await params;
  const { owner, role } = await applicant(base + "/" + project + "/ajukan");
  const p = await loadProject(project);
  if (!p || p.posted_by === owner) notFound();
  if (p.has_applied) redirect(base + "/" + project);
  const roles = positions(p, role.slugs);
  const start = p.event_start_date || p.event_date;
  return <div className={"dash-content " + s.scope}>
    <div className="dash-topline"><Link href={base + "?tab=proyek"}>← CARI PROYEK</Link><span>{role.label}</span></div>
    <header className={s.head}><div><span className="dash-eyebrow">AJUKAN LAMARAN</span><h1>{p.title}</h1>
      <p>{[p.poster?.name, p.location].filter(Boolean).join(" · ")}</p></div></header>
    <div className={s.layout}>
      <section className={s.panel}>
        <h2>Rincian proyek</h2>
        <dl><dt>Anggaran</dt><dd>{p.budget_range || "Belum disebutkan"}</dd>
          <dt>Batas lamaran</dt><dd>{dateText(p.deadline)}</dd>
          <dt>Mulai</dt><dd>{dateText(start)}</dd></dl>
        {start && <Link href={"/dashboard/kalender?tanggal=" + start}>Cek kalender ↗</Link>}
        <p>{p.description}</p>
        {p.requirements?.filter(r => roles.includes(r.sub_role_slug) && r.notes).map((r, i) =>
          <p key={i}><strong>{r.sub_role_slug.replaceAll("_", " ")}</strong> · {r.notes}</p>)}
      </section>
      <aside className={s.panel}><h2>Lamaranmu</h2>
        {roles.length && openFor(p, owner, todayWib()) && p.has_applied === false ?
          <ApplyForm project={project} roles={roles} brief={role.brief} /> :
          <p>Proyek ini tidak lagi menerima lamaran untuk profesimu.</p>}
      </aside>
    </div>
  </div>;
}
