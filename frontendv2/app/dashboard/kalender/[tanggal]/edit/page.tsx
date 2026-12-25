import Link from "next/link";
import { notFound, redirect } from "next/navigation";
import { requireProfessional } from "../../../_professional/server";
import { calendarPath, dateLabel, todayWib, validDate } from "../../calendar";
import { loadDay, loadOverrides } from "../../server";
import { ScheduleEditor } from "../../editor";
import s from "../../calendar.module.css";

export const metadata = { title: "Atur ketersediaan" };

export default async function EditSchedule({ params }: { params: Promise<{ tanggal: string }> }) {
  const { tanggal } = await params;
  if (!validDate(tanggal)) notFound();
  const owner = await requireProfessional(calendarPath + "/" + tanggal + "/edit");
  const back = calendarPath + "?tanggal=" + tanggal;
  if (tanggal < todayWib()) redirect(back);
  const [overrides, day] = await Promise.all([loadOverrides(owner.id), loadDay(owner.id, tanggal)]);
  const entry = overrides?.find(item => item.date === tanggal);
  return <div className={"dash-content " + s.scope}>
    <div className="dash-topline"><Link href={back}>← KALENDER</Link><span>{owner.role.label}</span></div>
    <div className={s.header}><div><span className="dash-eyebrow">ATUR KETERSEDIAAN · WIB</span>
      <h1>{dateLabel(tanggal)}</h1></div></div>
    {overrides && day ? <ScheduleEditor key={tanggal} date={tanggal} bookings={day.booking_count}
      entry={entry ? { date: tanggal, is_unavailable: entry.is_unavailable, max_capacity: entry.max_capacity, notes: entry.notes } : null} />
      : <p role="alert">Jadwal belum bisa dimuat. Muat ulang sebelum mengubahnya.</p>}
  </div>;
}
