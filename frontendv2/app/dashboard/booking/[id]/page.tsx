import Link from "next/link";
import { notFound } from "next/navigation";
import { accountGet } from "@/lib/auth-server";
import { requireProfessional } from "../../_professional/server";
import { base, choices, dateText, day, group, label, owns, period, price, validId, type Contract } from "../model";
import { Action } from "../../chat/controls";
import { Controls } from "../controls";
import s from "../booking.module.css";

export const metadata = { title: "Detail booking & kontrak" };

function clauses(value: unknown): string[] {
  if (Array.isArray(value)) return value.flatMap(clauses);
  if (value && typeof value === "object") {
    return Object.entries(value).flatMap(([key, item]) =>
      clauses(item).map(text => key.replaceAll("_", " ") + " — " + text));
  }
  return value == null || value === "" ? [] : [String(value)];
}

export default async function BookingDetail({ params }: { params: Promise<{ id: string }> }) {
  const { id } = await params;
  if (!validId(id)) notFound();
  const owner = await requireProfessional(base + "/" + id);
  const c = await accountGet<Contract>("contracts/" + id);
  if (!c) return <div className="dash-content"><Link href={base}>← Semua booking</Link>
    <p role="alert">Kontrak tidak ditemukan atau gagal dimuat.</p></div>;
  if (c.id !== id || !owns(c, owner.id)) notFound();
  const date = day(c.scheduled_start_date);
  const terms = clauses(c.dynamic_terms);
  const payments = clauses(c.payment_terms);
  return <div className={"dash-content " + s.scope}>
    <div className="dash-topline"><Link href={base}>← BOOKING &amp; KONTRAK</Link><span>{owner.role.label}</span></div>
    <header className={s.head}><div>
      <span className="dash-eyebrow">{c.contract_number || "DETAIL BOOKING"}</span>
      <h1>{c.title}</h1><p>{c.client?.name}</p>
    </div></header>
    <div className={s.layout}>
      <section className={s.panel}>
        <h2>Jadwal pekerjaan</h2>
        <dl>
          <dt>Periode</dt><dd>{period(c)}</dd>
          <dt>Tenggat</dt><dd>{dateText(c.deadline)}</dd>
          <dt>Status pekerjaan</dt><dd>{label(c.work_status)}</dd>
        </dl>
        {date && <Link href={"/dashboard/kalender?tanggal=" + date}>Cek ketersediaan di kalender ↗</Link>}
        {c.description && <><h2>Deskripsi</h2><p>{c.description}</p></>}
        <h2>Ketentuan kontrak</h2>
        {c.terms && <p>{c.terms}</p>}
        {terms.map((term, i) => <p key={i}>{i + 1}. {term}</p>)}
        {!terms.length && !c.terms && <p>Tidak ada ketentuan tambahan.</p>}
        {payments.length > 0 && <><h2>Ketentuan pembayaran</h2>{payments.map((text, i) => <p key={i}>{text}</p>)}</>}
        {c.revision_notes && <><h2>Catatan revisi</h2><p>{c.revision_notes}</p></>}
        {c.cancel_reason && <><h2>Alasan pembatalan</h2><p>{c.cancel_reason}</p></>}
      </section>
      <aside className={s.panel}>
        <span className="dash-eyebrow">NILAI KONTRAK</span>
        <strong className={s.amount}>{price(c.agreed_price)}</strong>
        <span className={s.badge} data-stage={group(c)}>{label(c.contract_status)}</span>
        <dl>
          {c.payment_status && <><dt>Pembayaran</dt><dd>{label(c.payment_status)}</dd></>}
          <dt>Klien</dt><dd>{c.client_signed_at ? "Ditandatangani" : c.client_approved ? "Disetujui" : "Menunggu"}</dd>
          <dt>Kamu</dt><dd>{c.creator_signed_at ? "Ditandatangani" : c.creator_approved ? "Disetujui" : "Menunggu"}</dd>
        </dl>
        {c.contract_status === "draft" && c.creator_approved && <p>Menunggu persetujuan klien.</p>}
        {c.contract_status === "cancel_requested" && <p>Hanya penerima permintaan pembatalan yang bisa menyetujuinya.</p>}
        {owner.canChat && <Action id={c.client_id} action="start" label="Chat dengan klien" />}
        {owner.canAccessProjects && <p><Link href={"/dashboard/proyek/" + id}>Progres &amp; hasil kerja ↗</Link></p>}
        <Controls id={id} version={c.updated_at} allowed={choices(c)} />
      </aside>
    </div>
  </div>;
}
