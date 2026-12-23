"use client";

import { useEffect, useRef, useState } from "react";
import { GOOGLE_WEB_CLIENT_ID } from "@/lib/google-config";

type GoogleCredential = { credential?: string };

declare global {
  interface Window {
    google?: {
      accounts: {
        id: {
          initialize: (options: { client_id: string; callback: (response: GoogleCredential) => void; ux_mode: "popup" }) => void;
          renderButton: (element: HTMLElement, options: { type: "standard"; theme: "outline"; size: "large"; text: "signin_with" | "signup_with"; shape: "rectangular"; width: number; locale: "id" }) => void;
        };
      };
    };
  }
}

export function GoogleSignIn({ mode, onCredential }: { mode: "login" | "register"; onCredential: (credential: string) => void }) {
  const clientId = GOOGLE_WEB_CLIENT_ID;
  const container = useRef<HTMLDivElement>(null);
  const callback = useRef(onCredential);
  const [ready, setReady] = useState(false);
  const [scriptError, setScriptError] = useState(false);

  useEffect(() => { callback.current = onCredential; }, [onCredential]);

  useEffect(() => {
    if (!clientId || !container.current) return;
    let active = true;
    const target = container.current;

    function renderButton() {
      if (!active || !window.google) return;
      target.replaceChildren();
      window.google.accounts.id.initialize({
        client_id: clientId!,
        ux_mode: "popup",
        callback: (response) => { if (response.credential) callback.current(response.credential); },
      });
      window.google.accounts.id.renderButton(target, {
        type: "standard", theme: "outline", size: "large",
        text: mode === "register" ? "signup_with" : "signin_with",
        shape: "rectangular", width: Math.min(target.clientWidth, 400), locale: "id",
      });
      setReady(true);
    }

    if (window.google) { renderButton(); return () => { active = false; }; }
    let script = document.querySelector<HTMLScriptElement>('script[data-kreavana-google="1"]');
    let created = false;
    if (!script) {
      script = document.createElement("script");
      script.src = "https://accounts.google.com/gsi/client";
      script.async = true;
      script.defer = true;
      script.dataset.kreavanaGoogle = "1";
      created = true;
    }
    const onError = () => { if (active) setScriptError(true); };
    script.addEventListener("load", renderButton);
    script.addEventListener("error", onError);
    if (created) document.head.appendChild(script);
    return () => { active = false; script.removeEventListener("load", renderButton); script.removeEventListener("error", onError); };
  }, [clientId, mode]);

  return <div className="auth-google-area">
    <div className="auth-divider"><span>atau</span></div>
    <div className="auth-google-button" ref={container} style={{ visibility: ready ? "visible" : "hidden", minHeight: ready ? 44 : 0 }} />
    {!ready && <button className="auth-google-placeholder" type="button" disabled><span aria-hidden="true">G</span>{mode === "register" ? "Daftar dengan Google" : "Lanjutkan dengan Google"}</button>}
    {!clientId && <p className="auth-security-note" role="alert">Login Google belum dikonfigurasi pada situs ini.</p>}
    {scriptError && <p className="auth-security-note" role="alert">Layanan Google sedang tidak tersedia. Gunakan formulir di atas.</p>}
  </div>;
}
