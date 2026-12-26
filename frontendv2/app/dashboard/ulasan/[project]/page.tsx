import Link from "next/link";
import { dateText } from "../../booking/model";
import { base, canDispute } from "../model";
import { context } from "../server";
import s from "../../booking/booking.module.css";
import ui from "../reviews.module.css";

export const metadata = { title: "Ulasan proyek" };
export default async function ProjectReviews({ params }: { params: Promise<{ project: string }> }) {
  const { project: id } = await params;
  const result = await context(id);
  if (!result) return <div className="dash-content"><Link href={base}>← Ulasan</Link><p role="alert">Ulasan gagal dimuat.</p></div>;
  const { role, project, received, sent, rate } = result;
  const path = base + "/" + id;
  return <div className={"dash-content " + s.scope}>
    <div className="dash-topline"><Link href={base}>← ULASAN &amp; REPUTASI</Link><span>{role.label}</span></div>
    <header className={s.head}><div><span className="dash-eyebrow">ULASAN PROYEK</span>
      <h1>{project.title}</h1><p>{project.poster?.name}</p></div></header>
    <div className={s.layout}>
      <section className={s.panel}><h2>Ulasan dari klien</h2>
        {received ? <article className={ui.review}>
          <header><strong>{received.reviewer?.name}</strong><b>★ {Number(received.rating)} / 5</b></header>
          <small>{dateText(received.created_at)}
            {received.is_on_time == null ? "" : received.is_on_time ? " · Tepat waktu" : " · Terlambat"}
            {received.delivery_days != null && " · " + received.delivery_days + " hari"}</small>
          <p>{received.comment || "Tanpa komentar"}</p>
          {received.dispute_status === "pending" && <p>Banding sedang ditinjau admin.</p>}
          {received.dispute_status === "upheld" && <p>Admin mempertahankan ulasan ini setelah peninjauan.</p>}
          {canDispute(received) && <Link href={path + "/banding"}>Ajukan banding ↗</Link>}
        </article> : <p>Belum ada ulasan klien yang bisa ditampilkan.</p>}
      </section>
      <aside className={s.panel}><h2>Ulasanmu untuk klien</h2>
        {sent ? <>
          <p>★ {Number(sent.rating)} / 5 · {dateText(sent.created_at)}</p>
          <p>{sent.comment || "Tanpa komentar"}</p>
          {result.hiddenUntil &&
            <p>Ulasan terkirim. Ulasan akan terlihat setelah klien menilai atau pada {dateText(result.hiddenUntil)}.</p>}
        </> : rate ? <p><Link href={path + "/nilai"}>Nilai klien ↗</Link></p> : <p>Penilaian belum tersedia.</p>}
        <Link href={base + "/klien"}>Proyek lainnya ↗</Link>
      </aside>
    </div>
  </div>;
}
