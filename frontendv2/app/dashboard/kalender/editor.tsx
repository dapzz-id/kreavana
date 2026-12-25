"use client";

import Link from "next/link";
import { useState, useTransition, type FormEvent } from "react";
import { changeSchedule } from "./actions";
import { calendarPath, type Override } from "./calendar";
import s from "./calendar.module.css";

export function ScheduleEditor({ date, bookings, entry }: {
  date: string; bookings: number; entry: Override | null;
}) {
  const [mode, setMode] = useState(entry?.is_unavailable || entry?.max_capacity === 0
    ? "closed" : entry?.max_capacity != null ? "custom" : "default");
  const [notes, setNotes] = useState(entry?.notes ?? "");
  const [pending, start] = useTransition();
  const [error, setError] = useState("");
  const standard = mode === "default" && !notes.trim();

  function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (pending || (standard && !entry)) return;
    const data = new FormData(event.currentTarget);
    if (standard && !window.confirm("Hapus pengaturan dan catatan tanggal ini? Kapasitas akan mengikuti profil.")) return;
    if (bookings && mode === "closed" && !window.confirm("Tutup tanggal ini? Pekerjaan terjadwal tetap berjalan.")) return;
    setError("");
    start(async () => {
      try { setError(await changeSchedule(date, standard ? "reset" : "save", data)); }
      catch { setError("Periksa kalender sebelum mencoba lagi. Koneksi ke server terputus."); }
    });
  }

  return <form className={s.panel + " " + s.editor} onSubmit={submit}>
    <h2>Ketersediaan harian</h2>
    <p>Ada {bookings} pekerjaan terjadwal. Mengubah kapasitas atau menutup tanggal tidak membatalkan pekerjaan.</p>
    <fieldset disabled={pending}>
      <label>Pengaturan tanggal
        <select name="mode" value={mode} onChange={event => setMode(event.target.value)}>
          <option value="default">Ikuti kapasitas profil</option>
          <option value="custom">Tentukan kapasitas khusus</option>
          <option value="closed">Tutup untuk pekerjaan baru</option>
        </select>
      </label>
      {mode === "custom" && <label>Batas pekerjaan per hari
        <input name="capacity" type="number" inputMode="numeric" required min={1} max={10000}
          defaultValue={entry?.max_capacity || ""} />
      </label>}
      <label>Catatan (opsional)
        <textarea name="notes" rows={4} maxLength={500} value={notes}
          onChange={event => setNotes(event.target.value)} aria-describedby="visibility" />
      </label>
      <small id="visibility">Catatan dapat dilihat pengguna lain. Hindari data pribadi. ({notes.length}/500)</small>
      {entry && !standard && <button type="button" className={s.reset}
        onClick={() => { setMode("default"); setNotes(""); }}>Kembalikan ke standar dan kosongkan catatan</button>}
      {error && <p role="alert">{error}</p>}
      <div className={s.actions}>
        <Link href={calendarPath + "?tanggal=" + date}>Batal</Link>
        <button className="dash-primary-link" disabled={!entry && standard} type="submit">
          {pending ? "Menyimpan…" : standard && entry ? "Hapus jadwal khusus" : "Simpan jadwal"}
        </button>
      </div>
    </fieldset>
  </form>;
}
