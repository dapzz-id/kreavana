"use client";

import Image from "next/image";
import Link from "next/link";
import { useRouter } from "next/navigation";
import { FormEvent, useEffect, useState } from "react";
import { GoogleSignIn } from "./google-sign-in";
import { TurnstileField } from "./turnstile-field";

type Mode = "login" | "register" | "verify" | "mfa" | "forgot" | "reset";
type AuthResult = { status?: boolean; message?: string; error_code?: string; email?: string; requires_2fa?: boolean; data?: { name?: string } };

function FieldIcon({ name }: { name: "user" | "at" | "mail" | "lock" | "code" }) {
  if (name === "at") return <span className="auth-input-icon" aria-hidden="true">@</span>;
  return <span className="auth-input-icon" aria-hidden="true"><svg width="19" height="19" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.7" strokeLinecap="round" strokeLinejoin="round">
    {name === "mail" ? <><rect x="3" y="5" width="18" height="14" rx="2"/><path d="m4 7 8 6 8-6"/></> : name === "lock" ? <><rect x="5" y="10" width="14" height="11" rx="2"/><path d="M8 10V7a4 4 0 0 1 8 0v3M12 14v3"/></> : name === "code" ? <><path d="M7 9 4 12l3 3m10-6 3 3-3 3M14 6l-4 12"/></> : <><circle cx="12" cy="8" r="4"/><path d="M4 21c0-4 3-7 8-7s8 3 8 7"/></>}
  </svg></span>;
}

export function AuthForm({ mode, next }: { mode: Mode; next: string }) {
  const router = useRouter();
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [confirmPassword, setConfirmPassword] = useState("");
  const [name, setName] = useState("");
  const [username, setUsername] = useState("");
  const [referral, setReferral] = useState("");
  const [institution, setInstitution] = useState("");
  const [code, setCode] = useState("");
  const [remember, setRemember] = useState(false);
  const [acknowledged, setAcknowledged] = useState(false);
  const [showPassword, setShowPassword] = useState(false);
  const [turnstile, setTurnstile] = useState("");
  const [turnstileReset, setTurnstileReset] = useState(0);
  const [busy, setBusy] = useState(false);
  const [checkingInstitution, setCheckingInstitution] = useState(false);
  const [institutionResult, setInstitutionResult] = useState("");
  const [error, setError] = useState("");
  const [notice, setNotice] = useState("");
  const needsTurnstile = !!process.env.NEXT_PUBLIC_TURNSTILE_SITE_KEY;
  const challengeMode = mode === "login" || mode === "register" || mode === "forgot";
  const missingTurnstileConfig = process.env.NODE_ENV === "production" && !needsTurnstile && challengeMode;

  useEffect(() => {
    if (mode !== "verify" && mode !== "reset") return;
    let active = true;
    const storedEmail = sessionStorage.getItem("kv_verify_email") || "";
    queueMicrotask(() => { if (active) setEmail(storedEmail); });
    return () => { active = false; };
  }, [mode]);

  useEffect(() => {
    if (mode !== "login") return;
    let active = true;
    fetch("/api/auth/refresh", { method: "POST", headers: { "Content-Type": "application/json" }, body: "{}" })
      .then((response) => response.json())
      .then((result: AuthResult) => { if (active && result.status === true) window.location.replace(next); })
      .catch(() => {});
    return () => { active = false; };
  }, [mode, next]);

  async function checkInstitution() {
    setInstitutionResult("");
    const value = institution.trim();
    if (!value) { setInstitutionResult("Isi kode instansi terlebih dahulu."); return; }
    setCheckingInstitution(true);
    try {
      const response = await fetch(`/api/auth/institution-lookup?${new URLSearchParams({ code: value })}`);
      const result = (await response.json()) as AuthResult;
      setInstitutionResult(response.ok && result.status === true ? `Terhubung dengan ${result.data?.name || "instansi terdaftar"}.` : result.message || "Kode tidak ditemukan.");
    } catch { setInstitutionResult("Pemeriksaan kode belum tersedia."); }
    finally { setCheckingInstitution(false); }
  }

  async function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault(); setError(""); setNotice("");
    if ((mode === "register" || mode === "reset") && password !== confirmPassword) { setError("Konfirmasi kata sandi tidak cocok."); return; }
    if (mode === "register" && !acknowledged) { setError("Konfirmasi bahwa Anda memahami proses verifikasi email."); return; }
    if (needsTurnstile && !turnstile && challengeMode) { setError("Selesaikan verifikasi keamanan terlebih dahulu."); return; }
    setBusy(true);
    const endpoint = mode === "verify" ? "verify-email" : mode === "mfa" ? "mfa-verify" : mode === "forgot" ? "forgot-password" : mode === "reset" ? "reset-password" : mode;
    const payload = mode === "login" ? { email, password, remember, cf_turnstile_token: turnstile }
      : mode === "register" ? { name, username, email, password, referral_code: referral, institution_code: institution, cf_turnstile_token: turnstile }
      : mode === "verify" ? { email, code }
      : mode === "mfa" ? { code }
      : mode === "forgot" ? { email, cf_turnstile_token: turnstile }
      : { email, code, password, password_confirmation: confirmPassword };
    try {
      const response = await fetch(`/api/auth/${endpoint}`, { method: "POST", headers: { "Content-Type": "application/json" }, body: JSON.stringify(payload) });
      const result = (await response.json()) as AuthResult;
      if (!response.ok || result.status !== true) {
        if (result.error_code === "email_not_verified") {
          sessionStorage.setItem("kv_verify_email", result.email || email);
          router.replace(`/verifikasi-email?next=${encodeURIComponent(next)}`);
          return;
        }
        setError(result.message || "Permintaan belum berhasil. Silakan coba lagi.");
        if (challengeMode) { setTurnstile(""); setTurnstileReset((value) => value + 1); }
        return;
      }
      if (mode === "login" && result.requires_2fa) router.replace(`/verifikasi-2fa?next=${encodeURIComponent(next)}`);
      else if (mode === "register") { sessionStorage.setItem("kv_verify_email", email); router.replace(`/verifikasi-email?next=${encodeURIComponent(next)}`); }
      else if (mode === "forgot") { sessionStorage.setItem("kv_verify_email", email); router.replace(`/atur-ulang-kata-sandi?next=${encodeURIComponent(next)}`); }
      else if (mode === "verify" || mode === "reset") { sessionStorage.removeItem("kv_verify_email"); router.replace(`/masuk?next=${encodeURIComponent(next)}`); }
      else { router.replace(next); router.refresh(); }
    } catch { setError("Koneksi ke layanan autentikasi terputus. Silakan coba lagi."); }
    finally { setBusy(false); }
  }

  async function resend() {
    setError(""); setNotice("");
    if (!email.trim()) { setError("Masukkan alamat email terlebih dahulu."); return; }
    setBusy(true);
    try {
      const response = await fetch("/api/auth/resend-verification", { method: "POST", headers: { "Content-Type": "application/json" }, body: JSON.stringify({ email }) });
      const result = (await response.json()) as AuthResult;
      if (response.ok && result.status === true) setNotice(result.message || "Kode baru telah dikirim.");
      else setError(result.message || "Kode belum dapat dikirim ulang.");
    } catch { setError("Koneksi terputus. Silakan coba lagi."); }
    finally { setBusy(false); }
  }

  async function submitGoogle(credential: string) {
    if (busy) return;
    setError(""); setNotice(""); setBusy(true);
    try {
      const response = await fetch("/api/auth/social", { method: "POST", headers: { "Content-Type": "application/json" }, body: JSON.stringify({ provider: "google", id_token: credential, remember }) });
      const result = (await response.json()) as AuthResult;
      if (!response.ok || result.status !== true) { setError(result.message || "Login Google belum berhasil. Silakan coba lagi."); return; }
      if (result.requires_2fa) router.replace(`/verifikasi-2fa?next=${encodeURIComponent(next)}`);
      else { router.replace(next); router.refresh(); }
    } catch { setError("Koneksi ke layanan Google terputus. Silakan coba lagi."); }
    finally { setBusy(false); }
  }

  const copy = {
    login: { title: "Selamat datang!", description: "Masuk ke akun Kreavana Anda untuk mengelola proyek dan kolaborasi.", sideTitle: "Ekosistem resmi kreator & industri", sideText: "Sistem kolaborasi terpadu penghubung kreator profesional, peluang proyek, dan instansi.", foot: "Layanan autentikasi resmi Kreavana. Gunakan akun terverifikasi Anda untuk mengakses sistem." },
    register: { title: "Daftar akun baru", description: "Lengkapi formulir di bawah ini untuk memulai di Kreavana.", sideTitle: "Pendaftaran akun resmi talenta & klien", sideText: "Bergabung bersama kreator, vendor, dan pelaku industri kreatif di seluruh Indonesia.", foot: "Data akun diproses dengan aman. Verifikasi email diperlukan setelah pendaftaran." },
    verify: { title: "Verifikasi email", description: "Masukkan kode enam digit yang dikirim ke alamat email Anda.", sideTitle: "Selesaikan verifikasi akun", sideText: "Pastikan alamat email Anda aktif agar akun Kreavana dapat digunakan.", foot: "Kode verifikasi memiliki batas waktu dan jumlah percobaan." },
    mfa: { title: "Verifikasi 2FA", description: "Masukkan kode dari aplikasi Authenticator Anda.", sideTitle: "Akun Anda lebih terlindungi", sideText: "Langkah tambahan ini memastikan hanya Anda yang dapat mengakses akun.", foot: "Jangan bagikan kode autentikasi kepada siapa pun." },
    forgot: { title: "Lupa kata sandi?", description: "Kami akan mengirim kode untuk mengatur ulang kata sandi Anda.", sideTitle: "Pulihkan akses akun", sideText: "Gunakan email yang terdaftar pada akun Kreavana Anda.", foot: "Kode pemulihan hanya dikirim ke email akun terdaftar." },
    reset: { title: "Atur ulang kata sandi", description: "Masukkan kode dari email dan buat kata sandi baru.", sideTitle: "Kembali berkarya", sideText: "Selesaikan pemulihan akun, lalu masuk dengan kata sandi baru.", foot: "Gunakan kata sandi yang kuat dan hanya Anda ketahui." },
  }[mode];

  function input(id: string, icon: "user" | "at" | "mail" | "lock" | "code", element: React.ReactNode, toggle = false) {
    return <div className="auth-input-wrap"><FieldIcon name={icon} />{element}{toggle && <button type="button" className="auth-password-toggle" onClick={() => setShowPassword((value) => !value)} aria-label={showPassword ? "Sembunyikan kata sandi" : "Tampilkan kata sandi"} aria-controls={id}>{showPassword ? "Sembunyikan" : "Lihat"}</button>}</div>;
  }

  return <section className={`auth-page auth-page-${mode}`}><div className="shell auth-layout">
    <aside className="auth-side"><div className="auth-side-brand"><span className="auth-logo"><Image src="/kreavana-logo.png" alt="" width={120} height={120} /></span><strong>KREAVANA</strong></div><h2>{copy.sideTitle}</h2><p>{copy.sideText}</p><div className="auth-side-emblem"><span className="auth-logo"><Image src="/kreavana-logo.png" alt="Logo Kreavana" width={160} height={160} /></span></div><small>{copy.foot}</small></aside>
    <div className="auth-card"><h1>{copy.title}</h1><p className="auth-description">{copy.description}</p>
      <form onSubmit={submit} className="auth-form"><div className="auth-fields">
        {mode === "register" && <><div className="auth-field"><label htmlFor="auth-name">Nama lengkap *</label>{input("auth-name", "user", <input id="auth-name" value={name} onChange={(event) => setName(event.target.value)} required maxLength={100} autoComplete="name" placeholder="Nama lengkap Anda" />)}</div><div className="auth-field"><label htmlFor="auth-username">Username *</label>{input("auth-username", "at", <input id="auth-username" value={username} onChange={(event) => setUsername(event.target.value)} required maxLength={50} autoComplete="username" placeholder="username_anda" />)}</div></>}
        {mode !== "mfa" && <div className="auth-field auth-field-wide"><label htmlFor="auth-email">{mode === "login" ? "Email atau username *" : "Alamat email *"}</label>{input("auth-email", "mail", <input id="auth-email" type={mode === "login" ? "text" : "email"} value={email} onChange={(event) => setEmail(event.target.value)} required maxLength={150} autoComplete={mode === "login" ? "username" : "email"} placeholder={mode === "login" ? "nama@email.com atau username" : "email@domain.com"} />)}</div>}
        {(mode === "login" || mode === "register" || mode === "reset") && <div className={`auth-field ${mode === "login" ? "auth-field-wide" : ""}`}><label htmlFor="auth-password">{mode === "reset" ? "Kata sandi baru *" : "Kata sandi *"}</label>{input("auth-password", "lock", <input id="auth-password" type={showPassword ? "text" : "password"} value={password} onChange={(event) => setPassword(event.target.value)} required minLength={mode === "login" ? undefined : 8} maxLength={1024} autoComplete={mode === "login" ? "current-password" : "new-password"} placeholder={mode === "login" ? "Masukkan kata sandi" : "Minimal 8 karakter"} />, true)}</div>}
        {(mode === "register" || mode === "reset") && <div className="auth-field"><label htmlFor="auth-confirm">Konfirmasi sandi *</label>{input("auth-confirm", "lock", <input id="auth-confirm" type={showPassword ? "text" : "password"} value={confirmPassword} onChange={(event) => setConfirmPassword(event.target.value)} required minLength={8} maxLength={1024} autoComplete="new-password" placeholder="Ulangi kata sandi" />, true)}</div>}
        {mode === "register" && <><div className="auth-field"><label htmlFor="auth-referral">Kode referral <span>(opsional)</span></label>{input("auth-referral", "code", <input id="auth-referral" value={referral} onChange={(event) => setReferral(event.target.value)} maxLength={24} placeholder="Contoh: KRV-XXXXXXX" />)}</div><div className="auth-field"><label htmlFor="auth-institution">Kode instansi / institusi / corporate <span>(opsional)</span></label><div className="auth-input-wrap"><FieldIcon name="code" /><input id="auth-institution" value={institution} onChange={(event) => { setInstitution(event.target.value); setInstitutionResult(""); }} maxLength={24} placeholder="Contoh: CORP-XXXXXXX / INST-XXXXXXX" /><button className="auth-inline-action" type="button" onClick={checkInstitution} disabled={checkingInstitution}>{checkingInstitution ? "..." : "Cek"}</button></div>{institutionResult && <small className="auth-institution-result" role="status">{institutionResult}</small>}</div></>}
        {(mode === "verify" || mode === "mfa" || mode === "reset") && <div className="auth-field auth-field-wide"><label htmlFor="auth-code">Kode verifikasi *</label>{input("auth-code", "code", <input id="auth-code" value={code} onChange={(event) => setCode(event.target.value)} required minLength={6} maxLength={mode === "mfa" ? 20 : 6} inputMode="numeric" autoComplete="one-time-code" placeholder="Masukkan kode" />)}</div>}
      </div>
      {mode === "login" && <div className="auth-form-extras"><label className="auth-check"><input type="checkbox" checked={remember} onChange={(event) => setRemember(event.target.checked)} /> Ingat saya</label><Link href={`/lupa-kata-sandi?next=${encodeURIComponent(next)}`}>Lupa kata sandi?</Link></div>}
      {mode === "register" && <label className="auth-check auth-register-check"><input type="checkbox" checked={acknowledged} onChange={(event) => setAcknowledged(event.target.checked)} required /> Saya memahami bahwa akun perlu verifikasi email setelah mendaftar.</label>}
      {challengeMode && <TurnstileField action={mode === "forgot" ? "forgot_password" : mode} onToken={setTurnstile} resetKey={turnstileReset} />}
      {error && <p className="auth-feedback auth-error" role="alert">{error}</p>}{notice && <p className="auth-feedback auth-success" role="status">{notice}</p>}
      <button className="auth-submit" type="submit" disabled={busy || missingTurnstileConfig}>{busy ? "Memproses..." : mode === "login" ? "Masuk" : mode === "register" ? "Daftar sekarang" : mode === "verify" ? "Verifikasi email" : mode === "mfa" ? "Verifikasi 2FA" : mode === "forgot" ? "Kirim kode pemulihan" : "Atur ulang kata sandi"}</button>
      </form>
      {(mode === "login" || mode === "register") && <GoogleSignIn mode={mode} onCredential={submitGoogle} />}
      {mode === "verify" && <button className="auth-resend" type="button" onClick={resend} disabled={busy}>Kirim ulang kode</button>}
      <p className="auth-switch">{mode === "login" ? <>Belum punya akun? <Link href={`/daftar?next=${encodeURIComponent(next)}`}>Daftar sekarang</Link></> : mode === "register" ? <>Sudah punya akun? <Link href={`/masuk?next=${encodeURIComponent(next)}`}>Masuk</Link></> : <>Kembali ke <Link href={`/masuk?next=${encodeURIComponent(next)}`}>halaman Masuk</Link></>}</p>
    </div>
  </div></section>;
}
