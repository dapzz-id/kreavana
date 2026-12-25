import Link from "next/link";
import { accountGet } from "@/lib/auth-server";
import { requireProfessional } from "../_professional/server";
import { calendarPath, knownStatus, monthOf, todayWib, validDate, type Day } from "./calendar";
import { availabilityPath, loadDay, loadOverrides } from "./server";
import { Calendar } from "./view";
import styles from "./calendar.module.css";

export const metadata = { title: "Kalender & jadwal" };

export default async function CalendarPage({ searchParams }: { searchParams: Promise<{ tanggal?: string }> }) {
  const today = todayWib();
  const { tanggal } = await searchParams;
  const date = validDate(tanggal) ? tanggal : today;
  const { id, role } = await requireProfessional(calendarPath + "?tanggal=" + date);
  const { start, end } = monthOf(date);
  const endpoint = availabilityPath(id);
  const [range, day, overrides, global] = await Promise.all([
    accountGet<{ days: Day[] }>(endpoint + "?start_date=" + start + "&end_date=" + end),
    loadDay(id, date), loadOverrides(id),
    accountGet<{ max_work_capacity: number | null }>(endpoint),
  ]);

  const days = Array.isArray(range?.days)
    ? range.days.filter(item => validDate(item.date) && item.date >= start && item.date <= end && knownStatus(item.availability_status))
    : [];
  const dates = overrides?.map(item => item.date).filter(item => item >= start && item <= end);
  return <div className={"dash-content " + styles.scope}>
    <div className="dash-topline"><Link href="/dashboard">← DASHBOARD</Link><span>{role.label}</span></div>
    <header className={styles.header}>
      <div><span className="dash-eyebrow">{role.label}</span><h1>Kalender &amp; jadwal</h1>
        <p>Pilih tanggal untuk melihat kapasitas dan mengatur ketersediaanmu.</p></div>
      <Link className={styles.capacity} href="/dashboard/profil-profesional/edit">
        <span>Kapasitas standar</span>
        <strong>{!global ? "Gagal dimuat" : global.max_work_capacity === null ? "Tanpa batas" : global.max_work_capacity + " pekerjaan"}</strong>
        <b aria-hidden="true">↗</b>
      </Link>
    </header>
    <Calendar key={date} initial={date} today={today} days={days} detail={day} customDates={dates ?? null} />
  </div>;
}
