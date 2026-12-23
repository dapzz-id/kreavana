"use client";

import Script from "next/script";
import { useEffect, useRef } from "react";

declare global {
  interface Window {
    turnstile?: {
      render: (element: HTMLElement, options: { sitekey: string; action: string; callback: (token: string) => void; "expired-callback": () => void; "error-callback": () => void }) => string;
      reset: (id: string) => void;
      remove: (id: string) => void;
    };
  }
}

export function TurnstileField({ action, onToken, resetKey }: { action: "login" | "register" | "forgot_password"; onToken: (token: string) => void; resetKey: number }) {
  const siteKey = process.env.NEXT_PUBLIC_TURNSTILE_SITE_KEY;
  const container = useRef<HTMLDivElement>(null);
  const widgetId = useRef<string | null>(null);
  const tokenCallback = useRef(onToken);

  useEffect(() => { tokenCallback.current = onToken; }, [onToken]);
  useEffect(() => {
    if (widgetId.current) window.turnstile?.reset(widgetId.current);
  }, [resetKey]);
  useEffect(() => () => {
    if (widgetId.current) window.turnstile?.remove(widgetId.current);
  }, []);

  if (!siteKey) return process.env.NODE_ENV === "production" ? <p className="auth-security-note" role="alert">Verifikasi keamanan belum dikonfigurasi untuk situs ini.</p> : null;

  return <div className="auth-turnstile"><Script src="https://challenges.cloudflare.com/turnstile/v0/api.js?render=explicit" strategy="afterInteractive" onReady={() => {
    if (!container.current || !window.turnstile || widgetId.current) return;
    widgetId.current = window.turnstile.render(container.current, {
      sitekey: siteKey,
      action,
      callback: (token) => tokenCallback.current(token),
      "expired-callback": () => tokenCallback.current(""),
      "error-callback": () => tokenCallback.current(""),
    });
  }} /><div ref={container} /></div>;
}
