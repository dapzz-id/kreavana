"use client";

import { useState, useTransition } from "react";
import { actions, type Action } from "./model";
import { updateBooking } from "./actions";
import s from "./booking.module.css";

const prompts = {
  approve: "Saya sudah membaca dan menyetujui ketentuan kontrak ini.",
  start: "Konfirmasi jadwal langsung mengubah status pekerjaan menjadi berjalan.",
  submit_work: "Klien akan diminta meninjau pekerjaan. Pastikan hasil sudah disampaikan.",
  request_cancellation: "Pembatalan masih memerlukan persetujuan klien.",
  confirm_cancellation: "Kontrak akan dibatalkan. Jika kamu yang mengajukan, tunggu persetujuan klien.",
};

export function Controls({ id, version, allowed }: { id: string; version: string; allowed: Action[] }) {
  const [selected, select] = useState<Action>();
  const [error, setError] = useState("");
  const [pending, start] = useTransition();
  const [success, setSuccess] = useState(false);
  return <div className={s.controls}>
    {success && <p role="status">Perubahan tersimpan.</p>}
    {!selected ? allowed.map(action => <button key={action} data-danger={action.includes("cancellation")}
      onClick={() => { setSuccess(false); select(action); }}>{actions[action]}</button>) :
      <form onSubmit={event => {
        event.preventDefault();
        const reason = String(new FormData(event.currentTarget).get("reason") ?? "");
        setError("");
        start(async () => {
          try {
            const message = await updateBooking(id, version, selected, reason);
            if (message) setError(message);
            else { select(undefined); setSuccess(true); }
          } catch { setError("Muat ulang untuk memeriksa status terbaru."); }
        });
      }}>
        <strong>{actions[selected]}</strong>
        <p>{prompts[selected]}</p>
        {selected === "request_cancellation" && <label>Alasan pembatalan
          <textarea required name="reason" rows={4} maxLength={1000} disabled={pending} />
        </label>}
        {error && <p role="alert">{error}</p>}
        <button disabled={pending} type="submit">{pending ? "Memproses…" : "Ya, lanjutkan"}</button>
        <button disabled={pending} data-danger="true" type="button" onClick={() => { select(undefined); setError(""); }}>Kembali</button>
      </form>}
  </div>;
}
