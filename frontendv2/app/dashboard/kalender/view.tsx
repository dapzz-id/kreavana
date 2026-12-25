"use client";

import Link from "next/link";
import { useRouter } from "next/navigation";
import { useState, useTransition } from "react";
import { calendarPath, dateLabel, labels, monthOf, validDate, type Day, type Detail } from "./calendar";
import { selectDay } from "./actions";
import s from "./calendar.module.css";

function href(date: string) {
  return calendarPath + "?tanggal=" + date;
}

export function Calendar({ initial, today, days, detail, customDates }: {
  initial: string; today: string; days: Day[]; detail: Detail | null; customDates: string[] | null;
}) {
  const router = useRouter();
  const [selected, setSelected] = useState(initial);
  const [selection, setInfo] = useState<Detail | null>();
  const info = selection === undefined ? detail : selection;
  const [pending, start] = useTransition();
  const month = monthOf(initial);
  const statuses = new Map(days.map(day => [day.date, day.availability_status]));
  if (info) statuses.set(info.date, info.availability_status);
  const complete = month.days.every(date => statuses.has(date));

  function choose(date: string) {
    setSelected(date);
    setInfo(null);
    start(async () => {
      try { setInfo(await selectDay(date)); }
      catch { setInfo(null); }
    });
  }

  return <div className={s.layout}>
    <section className={s.panel} aria-label="Kalender bulanan">
      <div className={s.toolbar}>
        <h2>{dateLabel(initial, true)}</h2>
        <nav aria-label="Pilih bulan">
          {validDate(month.previous) && <Link prefetch={false} href={href(month.previous)} aria-label="Bulan sebelumnya">‹</Link>}
          <button type="button" onClick={() => {
            if (month.days.includes(today)) choose(today);
            else router.push(href(today));
          }} disabled={pending}>Hari ini</button>
          {validDate(month.next) && <Link prefetch={false} href={href(month.next)} aria-label="Bulan berikutnya">›</Link>}
        </nav>
      </div>
      {!complete && <p role="alert">Sebagian status belum dimuat. <button onClick={() => router.refresh()}>Coba lagi</button></p>}
      <div className={s.grid}>
        {["Sen","Sel","Rab","Kam","Jum","Sab","Min"].map(name => <span key={name}>{name}</span>)}
        {month.days.map((date, i) => {
          const status = statuses.get(date);
          const label = status ? labels[status] : "Belum dimuat";
          const custom = customDates?.includes(date);
          return <button type="button" key={date} style={i === 0 ? { gridColumnStart: month.offset + 1 } : undefined}
            onClick={() => choose(date)} disabled={pending} aria-pressed={date === selected}
            aria-label={[dateLabel(date), label, custom && "Jadwal khusus"].filter(Boolean).join(", ")}
            aria-current={date === today ? "date" : undefined} data-past={date < today}>
            <strong>{i + 1}</strong>{custom && <i aria-hidden="true">◆</i>}
            <span><b data-status={status} /><small>{label}</small></span>
          </button>;
        })}
      </div>
      <div className={s.legend}>
        {Object.entries(labels).map(([status, label]) =>
          <span key={status}><b data-status={status} />{label}</span>)}
        {customDates && <span>◆ Khusus</span>}
      </div>
      {customDates === null && <p>Penanda jadwal khusus gagal dimuat.</p>}
    </section>
    <aside className={s.panel + " " + s.details} aria-live="polite" aria-busy={pending}>
      <span className="dash-eyebrow">RINCIAN HARIAN · WIB</span>
      <h2>{dateLabel(selected)}</h2>
      {pending ? <p>Memuat jadwal…</p> : !info || info.date !== selected ?
        <p>Rincian gagal dimuat. <button onClick={() => choose(selected)}>Coba lagi</button></p> : <>
        <div className={s.tag}><b data-status={info.availability_status} />{labels[info.availability_status]}</div>
        <dl>
          <dt>Batas pekerjaan</dt><dd>{info.effective_capacity ?? "Tanpa batas"}</dd>
          <dt>Pekerjaan terjadwal</dt><dd>{info.booking_count}</dd>
          <dt>Sisa kapasitas</dt><dd>{info.remaining_capacity ?? "Tanpa batas"}</dd>
        </dl>
        <Link className={s.bookings} href={"/dashboard/booking?tanggal=" + selected}>Lihat booking tanggal ini ↗</Link>
        {customDates?.includes(selected) && <strong className={s.hint}>Jadwal khusus</strong>}
        {info.notes && <p className={s.note}>{info.notes}</p>}
        {selected < today ? <p>Tanggal yang sudah lewat tidak dapat diubah.</p> :
          <Link prefetch={false} className={"dash-primary-link " + s.edit} href={calendarPath + "/" + selected + "/edit"}>
            Atur ketersediaan <span aria-hidden="true">↗</span>
          </Link>}
      </>}
    </aside>
  </div>;
}
