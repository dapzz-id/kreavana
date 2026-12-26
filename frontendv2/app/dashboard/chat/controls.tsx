"use client";

import { useEffect, useState, useTransition } from "react";
import { useRouter } from "next/navigation";
import { manage } from "./actions";
import ui from "./inbox.module.css";

export function Refresh() {
  const router = useRouter();
  useEffect(() => {
    const timer = setInterval(() => { if (!document.hidden) router.refresh(); }, 30000);
    return () => clearInterval(timer);
  }, [router]);
  return <button className={ui.secondary} onClick={() => router.refresh()}>Perbarui</button>;
}

export function Action({ id, action, label }: { id?: string; action: string; label: string }) {
  const [pending, start] = useTransition();
  const [error, report] = useState(false);
  return <span><button className={ui.secondary} disabled={pending} onClick={() => {
    if (action === "deleteAlert" && !window.confirm("Hapus notifikasi ini?")) return;
    report(false);
    start(async () => {
      try { report(!await manage(action, id)); }
      catch { report(true); }
    });
  }}>{pending ? "Memproses…" : label}</button>
    {error && <small role="alert"> Gagal. Muat ulang untuk memeriksa.</small>}</span>;
}
