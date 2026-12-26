"use client";

import Link from "next/link";
import { useState, useTransition, type FormEvent } from "react";
import { change, preview } from "./actions";
import { amount, base, money, type Provider, type Quote } from "./model";
import s from "./wallet.module.css";

function useChange(action: "queue" | "cancel" | "pin") {
  const [pending, start] = useTransition();
  const [error, report] = useState("");
  function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (pending) return;
    if (action === "cancel" && !window.confirm("Batalkan permintaan penarikan ini?")) return;
    const data = new FormData(event.currentTarget);
    event.currentTarget.querySelectorAll<HTMLInputElement>('input[type="password"]').forEach(field => field.value = "");
    report("");
    start(async () => {
      try { report(await change(action, data)); }
      catch { report("Konfirmasi belum diterima. Periksa kembali dompet."); }
    });
  }
  return { pending, submit, error, report };
}

export function Cancel({ id }: { id: string }) {
  const { pending, submit, error } = useChange("cancel");
  return <form method="post" onSubmit={submit}><input type="hidden" name="key" value={id} />
    <button disabled={pending}>Batalkan permintaan</button>{error && <p role="alert">{error}</p>}
  </form>;
}

export function Setup() {
  const { pending, submit, error } = useChange("pin");
  return <form method="post" onSubmit={submit} className={s.form}>
    <p>Gunakan 6–8 angka. Jangan bagikan PIN kepada siapa pun.</p>
    <label>PIN baru<input required type="password" autoComplete="new-password" inputMode="numeric" name="pin" pattern="[0-9]{6,8}" maxLength={8} /></label>
    <label>Ulangi PIN<input required type="password" autoComplete="new-password" inputMode="numeric" name="confirm" pattern="[0-9]{6,8}" maxLength={8} /></label>
    {error && <p role="alert">{error}</p>}
    <button disabled={pending}>{pending ? "Menyimpan…" : "Buat PIN"}</button>
  </form>;
}

export function Withdrawal({ providers, balance, requestKey }: { providers: Provider[]; balance: number; requestKey: string }) {
  const [provider, choose] = useState("");
  const [number, account] = useState("");
  const [input, edit] = useState("");
  const [quote, show] = useState<Quote>();
  const [loading, start] = useTransition();
  const { pending, submit, error, report } = useChange("queue");
  function estimate(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    const value = amount(input);
    if (!value || value > balance) return report("Minimal Rp10.000 dan tidak boleh melebihi saldo.");
    report("");
    start(async () => {
      try {
        const result = await preview(provider, input);
        if (result) show(result);
        else report("Estimasi tidak tersedia. Periksa nominal dan penyedia.");
      } catch { report("Gagal memuat estimasi."); }
    });
  }
  return <form className={s.form} onSubmit={quote ? submit : estimate}>
    <h2>{quote ? "Periksa permintaan" : "Tujuan penarikan"}</h2>
    <p>Permintaan masuk antrean untuk diperiksa. Saldo tidak dipotong atau ditahan dan dana belum ditransfer.</p>
    <fieldset disabled={loading || pending}>
      {!quote ? <>
        <label>Bank atau dompet digital<select required value={provider} onChange={e => choose(e.target.value)}>
          <option value="">Pilih penyedia</option>
          {providers.map(p => <option key={p.id} value={p.id}>{p.name} · {p.type === "bank" ? "Bank" : "Dompet digital"}</option>)}
        </select></label>
        <label>Nomor rekening atau ponsel<input required inputMode="numeric" pattern="[0-9]{6,30}" maxLength={30}
          autoComplete="off" value={number} onChange={e => account(e.target.value)} /></label>
        <label>Nominal (Rp)<input required inputMode="numeric" pattern="[1-9][0-9]{4,12}" placeholder="Minimal 10000"
          value={input} onChange={e => edit(e.target.value)} /></label>
      </> : <>
        <input type="hidden" name="key" value={requestKey} />
        <input type="hidden" name="provider_id" value={provider} />
        <input type="hidden" name="provider" value={quote.provider} />
        <input type="hidden" name="account_number" value={number} />
        <input type="hidden" name="amount" value={input} />
        <input type="hidden" name="fee" value={quote.fee} />
        <dl><dt>Tujuan</dt><dd>{quote.provider} •••• {number.slice(-4)}</dd>
          <dt>Nominal</dt><dd>{money(input)}</dd><dt>Estimasi biaya</dt><dd>{money(quote.fee)}</dd>
          <dt>Estimasi diterima</dt><dd>{money(quote.net)}</dd></dl>
        <label>PIN dompet<input type="password" required inputMode="numeric" autoComplete="off" pattern="[0-9]{4,8}" name="pin" maxLength={8} /></label>
      </>}
      {error && <p role="alert">{error}</p>}
      <footer>{quote ? <button type="button" onClick={() => { show(undefined); report(""); }}>Ubah</button> : <Link href={base}>Batal</Link>}
        <button type="submit">{loading || pending ? "Memproses…" : quote ? "Ajukan penarikan" : "Lihat estimasi"}</button></footer>
    </fieldset>
  </form>;
}
