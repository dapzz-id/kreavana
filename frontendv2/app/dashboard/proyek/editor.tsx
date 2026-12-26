"use client";

import Link from "next/link";
import { useState, useTransition, type FormEvent } from "react";
import { accept, base, maxSize } from "./model";
import { save } from "./actions";
import s from "./project.module.css";

export function Editor({ id, version, action, progress }: {
  id: string; version: string; action: "progres" | "kirim"; progress: number;
}) {
  const [pending, start] = useTransition();
  const [error, report] = useState("");
  const [upload, toggle] = useState(false);
  const [value, change] = useState(String(progress));
  function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (pending) return;
    const data = new FormData(event.currentTarget);
    const file = data.get("file");
    if (file instanceof File && file.size > maxSize) return report("Ukuran maksimal 5 MB. Gunakan tautan untuk berkas lebih besar.");
    report("");
    start(async () => {
      try { report(await save(id, version, action, data)); }
      catch { report("Periksa detail proyek sebelum mencoba lagi."); }
    });
  }
  return <form onSubmit={submit} className={s.form}>
    <fieldset disabled={pending}>
      {action === "progres" ? <>
        <label>Progres baru (%)
          <input type="number" required min={0} max={99} name="progress" value={value} onChange={e => change(e.target.value)} />
        </label>
        <progress className={s.bar} max={100} value={Number(value) || 0} aria-label="Pratinjau progres" />
        <p>Progres saat ini {progress}%. Kamu bisa mencatat hingga 99%. Kirim hasil kerja agar klien dapat meninjaunya.</p>
      </> : <>
        <label>Judul hasil kerja<input name="title" required maxLength={200} /></label>
        <label>Cara pengiriman<select value={upload ? "file" : "link"} onChange={e => toggle(e.target.value === "file")}>
          <option value="link">Tautan HTTPS</option><option value="file">Unggah berkas</option>
        </select></label>
        {upload ? <>
          <label>Berkas (maksimal 5 MB)<input type="file" name="file" required accept={accept} /></label>
          <p>Audio, video, gambar, atau PDF. Berkas disimpan secara publik. Untuk hasil privat atau lebih besar, gunakan tautan dengan akses terbatas.</p>
        </> : <label>Tautan hasil kerja<input name="url" type="url" required maxLength={1000} pattern="https://.+" placeholder="https://" /></label>}
        <label>Catatan untuk klien (opsional)<textarea name="notes" rows={4} maxLength={1000} /></label>
        <p>Klien akan menerima pemberitahuan dan pekerjaan masuk tahap tinjauan.</p>
      </>}
      {error && <p role="alert">{error}</p>}
      <footer><Link href={base + "/" + id}>Batal</Link>
        <button type="submit" disabled={action === "progres" && Number(value) === progress}>
          {pending ? "Memproses…" : action === "kirim" ? "Kirim untuk ditinjau" : "Simpan progres"}
        </button></footer>
    </fieldset>
  </form>;
}
