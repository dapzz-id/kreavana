"use client";

import { useCallback, useEffect, useRef, useState, type FormEvent } from "react";
import { devicesFor, manage, readThread, register, send } from "./actions";
import { display, identity, seal } from "./device";
import { clean, type Message } from "./model";
import ui from "./inbox.module.css";

type Device = Awaited<ReturnType<typeof identity>>;
type State = { items: Message[]; page: number; pages: number; unread: number };

export function Thread({ id, owner, group }: { id: string; owner: string; group: boolean }) {
  const device = useRef<Device>(undefined);
  const viewport = useRef<HTMLDivElement>(null);
  const busy = useRef(false);
  const sequence = useRef(0);
  const [state, set] = useState<State>();
  const [reply, choose] = useState<Message>();
  const [draft, edit] = useState("");
  const [pending, lock] = useState(false);
  const [error, report] = useState("");
  const [ready, enable] = useState(false);

  const refresh = useCallback(async (page: number, force = false) => {
    const request = ++sequence.current;
    const key = device.current;
    const data = await readThread(id, key?.id ?? "", page);
    if (!data) throw new Error();
    const items = await Promise.all(data.items.reverse().map(async m => ({ ...m, text: await display(m, key) })));
    if (request !== sequence.current) return;
    const box = viewport.current;
    const scroll = force || !box || box.scrollHeight - box.scrollTop - box.clientHeight < 60;
    set({ ...data, items });
    if (scroll) requestAnimationFrame(() => { if (viewport.current) viewport.current.scrollTop = viewport.current.scrollHeight; });
  }, [id]);

  useEffect(() => {
    let active = true;
    async function init() {
      try {
        const key = await identity(owner);
        if (!active) return;
        const registered = "kv-chat-device:" + owner;
        if (key && (localStorage.getItem(registered) === key.id || await register(owner, key.id, key.spki))) {
          localStorage.setItem(registered, key.id);
          device.current = key;
          enable(true);
        }
      } catch { /* Older unencrypted messages can still be read. */ }
      if (active) {
        try { await refresh(1, true); }
        catch { report("Pesan gagal dimuat. Muat ulang halaman."); }
      }
    }
    void init();
    return () => { active = false; };
  }, [owner, refresh]);

  const page = state?.page;
  useEffect(() => {
    if (page !== 1) return;
    const timer = setInterval(async () => {
      if (document.hidden || busy.current) return;
      busy.current = true;
      try { await refresh(1); }
      catch { report("Pembaruan gagal. Coba perbarui lagi."); }
      finally { busy.current = false; }
    }, 15000);
    return () => clearInterval(timer);
  }, [page, refresh]);

  async function run(work: () => Promise<void>) {
    if (pending) return;
    lock(true);
    report("");
    busy.current = true;
    try { await work(); }
    catch { report("Belum ada konfirmasi. Periksa percakapan sebelum mengulang."); }
    finally { lock(false); busy.current = false; }
  }

  function submit(event: FormEvent) {
    event.preventDefault();
    const text = clean(draft);
    if (!text || !device.current) return;
    void run(async () => {
      const recipients = await devicesFor(id);
      if (!recipients?.devices.some(d => d.id === device.current?.id && d.spki === device.current.spki) || (!recipients.complete && (group || !recipients.noPeer))) {
        report("Perangkat peserta belum siap untuk enkripsi. Minta peserta membuka chat dan coba lagi.");
        return;
      }
      if (!recipients.complete && !window.confirm("Penerima belum memiliki perangkat terdaftar. Kirim pesan ini tanpa enkripsi ujung ke ujung?")) return;
      const payload = recipients.complete ? await seal(text, recipients.devices) : text;
      if (!await send(id, owner, reply?.id ?? "", payload)) throw new Error();
      edit("");
      choose(undefined);
      await refresh(1, true);
    });
  }

  return <section className={ui.thread} aria-label="Percakapan">
    {state && <nav>
      {state.pages > 1 && <>
        <button disabled={pending || state.page >= state.pages} onClick={() => run(() => refresh(state.page + 1, true))}>← Lama</button>
        {state.page} / {state.pages}
        <button disabled={pending || state.page === 1} onClick={() => run(() => refresh(state.page - 1, true))}>Baru →</button>
      </>}
      <button disabled={pending} onClick={() => run(() => refresh(1, true))}>Perbarui</button>
      {state.unread > 0 && <button disabled={pending} onClick={() => run(async () => {
        if (!await manage("read", id)) throw new Error();
        await refresh(state.page);
      })}>Tandai dibaca ({state.unread})</button>}
    </nav>}
    <div className={ui.messages} ref={viewport} role="log">
      {!state ? !error && <p>Memuat pesan…</p> : !state.items.length ? <p>Belum ada pesan.</p> :
        state.items.map(m => <article key={m.id} data-own={m.isMe}>
          {group && !m.isMe && <strong>{m.sender}</strong>}
          {m.reply && <blockquote>{state.items.find(r => r.id === m.reply)?.text.slice(0, 140) ?? "Balasan untuk pesan lain"}</blockquote>}
          <p>{m.text}</p>
          <footer><small>{m.time}{m.isMe && !group && (m.isRead ? " · Dibaca" : " · Terkirim")}</small>
            <button disabled={pending} onClick={() => choose(m)}>Balas</button>
            <button disabled={pending} onClick={() => {
              if (window.confirm("Hapus pesan ini hanya untuk akunmu?")) void run(async () => {
                if (!await manage("hide", id, m.id)) throw new Error();
                if (reply?.id === m.id) choose(undefined);
                await refresh(state.page);
              });
            }}>Hapus</button>
          </footer>
        </article>)}
    </div>
    <form onSubmit={submit} method="post">
      {error && <p role="alert">{error}</p>}
      {state && !ready && <p>Perangkat belum terdaftar. Aktifkan penyimpanan situs dan muat ulang untuk mengirim pesan.</p>}
      {reply && <blockquote>Balas {reply.sender} · {reply.text.slice(0, 100)} <button type="button" onClick={() => choose(undefined)}>Batal</button></blockquote>}
      <div><textarea rows={2} maxLength={2000} aria-label="Pesan" placeholder="Tulis pesan…" disabled={pending || !ready}
        value={draft} onChange={e => edit(e.target.value)} />
        <button disabled={pending || !ready || !clean(draft)}>Kirim</button></div>
      <small>Perangkat ini menyimpan kunci chat di browser. Menghapus data situs dapat menghilangkan akses ke pesan lama.</small>
    </form>
  </section>;
}
