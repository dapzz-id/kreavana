"use client";

import { useState, useTransition, type FormEvent } from "react";
import { send } from "./actions";
import s from "../booking/booking.module.css";
import ui from "./forms.module.css";

function useSubmit(project: string, id: string | null, notes = "") {
  const [error, setError] = useState("");
  const [pending, start] = useTransition();
  function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (pending) return;
    const data = new FormData(event.currentTarget);
    if (id) data.set("previousNotes", notes);
    setError("");
    start(async () => {
      try { setError(await send(project, id, data)); }
      catch { setError("Periksa status lamaran sebelum mencoba lagi."); }
    });
  }
  return { error, submit, pending, clear: () => setError("") };
}

function Fee({ counter = false }: { counter?: boolean }) {
  return <>
    <label>{counter ? "Tarif balik" : "Tarif yang diajukan"} (Rp)
      <input name="price" required type="text" inputMode="numeric" maxLength={13} pattern="[1-9][0-9]{0,12}"
        title="Masukkan nominal rupiah tanpa titik atau koma" placeholder="Angka tanpa titik atau koma" />
    </label>
    <label>Catatan untuk klien (opsional)<textarea name="notes" rows={3} maxLength={1000} /></label>
  </>;
}

export function ApplyForm({ project, roles, brief }: { project: string; roles: string[]; brief: string }) {
  const { error, submit, pending } = useSubmit(project, null);
  return <form onSubmit={submit} className={ui.form}>
    <label>Posisi<select name="role" required>{roles.map(slug =>
      <option value={slug} key={slug}>{slug.replaceAll("_", " ")}</option>)}</select></label>
    <label>Pesan lamaran<textarea name="pitch" required minLength={10} maxLength={2000} rows={6} placeholder={brief} /></label>
    <Fee />
    {error && <p role="alert">{error}</p>}
    <button disabled={pending}>{pending ? "Mengirim…" : "Kirim lamaran"}</button>
  </form>;
}

const replies = { accept: "Terima tawaran", counter: "Ajukan tarif balik", decline: "Tolak tawaran" };
export function Respond({ project, id, amount, notes }: { project: string; id: string; amount: number; notes: string }) {
  const [choice, choose] = useState<keyof typeof replies>();
  const { error, submit, pending, clear } = useSubmit(project, id, notes);
  return <div className={s.controls}>
    {!choice ? (Object.keys(replies) as (keyof typeof replies)[]).map(key =>
      <button key={key} data-danger={key !== "accept"} onClick={() => choose(key)}>{replies[key]}</button>) :
      <form onSubmit={submit} className={ui.form}>
        <input type="hidden" name="expected" value={amount} />
        <input type="hidden" name="action" value={choice} />
        {choice === "counter" ? <Fee counter /> : <p>{choice === "accept"
          ? "Setujui tarif ini? Klien masih perlu memfinalisasi lamaran."
          : "Tolak tarif ini? Lamaran tetap dapat dipertimbangkan klien."}</p>}
        {error && <p role="alert">{error}</p>}
        <button disabled={pending}>{pending ? "Mengirim…" : replies[choice]}</button>
        <button type="button" data-danger="true" disabled={pending} onClick={() => { clear(); choose(undefined); }}>Kembali</button>
      </form>}
  </div>;
}
