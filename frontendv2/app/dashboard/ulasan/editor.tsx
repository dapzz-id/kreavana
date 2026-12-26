"use client";

import Link from "next/link";
import { useState, useTransition, type FormEvent } from "react";
import { base } from "./model";
import { submit } from "./actions";
import ui from "./reviews.module.css";

export function Editor({ id, target, mode }: { id: string; target: string; mode: "nilai" | "banding" }) {
  const [pending, start] = useTransition();
  const [error, report] = useState("");
  const [rating, select] = useState(0);
  function send(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (pending) return;
    const data = new FormData(event.currentTarget);
    report("");
    start(async () => {
      try { report(await submit(id, target, mode, data)); }
      catch { report("Periksa detail ulasan sebelum mencoba lagi."); }
    });
  }
  return <form method="post" className={ui.form} onSubmit={send}>
    <fieldset disabled={pending}>
      {mode === "nilai" ? <>
        <fieldset className={ui.stars}><legend>Rating klien</legend>
          {[1, 2, 3, 4, 5].map(n => <label key={n}>
            <input type="radio" name="rating" value={n} aria-label={n + " bintang"} required
              checked={rating === n} onChange={() => select(n)} />
            <span aria-hidden="true" data-lit={n <= rating}>★</span>
          </label>)}
        </fieldset>
        <label>Komentar (opsional)<textarea name="comment" rows={5} maxLength={1000}
          placeholder="Bagaimana komunikasi, arahan, dan kerja sama dengan klien?" /></label>
        <p>Hanya satu ulasan per proyek. Ulasan tampil setelah kedua pihak memberi nilai atau setelah tujuh hari.</p>
      </> : <>
        <label>Alasan banding<textarea name="reason" required minLength={10} maxLength={1000} rows={6}
          placeholder="Jelaskan bagian ulasan yang tidak sesuai dan kronologi pekerjaan." /></label>
        <label>Tautan bukti (opsional)<input type="url" name="evidence" maxLength={500} placeholder="https://" pattern="https://.+" /></label>
        <p>Alasan dan tautan dapat terlihat oleh pengguna lain. Hindari data pribadi dan batasi akses berkas bukti.</p>
      </>}
      {error && <p role="alert">{error}</p>}
      <footer><Link href={base + "/" + id}>Batal</Link>
        <button disabled={pending}>{pending ? "Mengirim…" : mode === "nilai" ? "Kirim ulasan" : "Ajukan banding"}</button>
      </footer>
    </fieldset>
  </form>;
}
