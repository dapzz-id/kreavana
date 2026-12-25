import { NextRequest, NextResponse } from "next/server";
import { ACCESS_COOKIE, authBackendUrl, MFA_COOKIE, REFRESH_COOKIE } from "@/lib/auth-server";
import { GOOGLE_WEB_CLIENT_ID } from "@/lib/google-config";

type Context = { params: Promise<{ action: string }> };
type JsonRecord = Record<string, unknown>;
type AuthBody = { status?: boolean; message?: string; error_code?: string; requires_2fa?: boolean; data?: JsonRecord };

const backendRefreshName = process.env.BACKEND_REFRESH_COOKIE_NAME || "refresh_token";
const secureCookie = process.env.NODE_ENV === "production";
const REMEMBER_COOKIE = "kv_remember";

function sameOrigin(request: NextRequest): boolean {
  const origin = request.headers.get("origin");
  if (!origin) return false;
  if (origin === request.nextUrl.origin) return true;
  const host = (request.headers.get("x-forwarded-host") || request.headers.get("host") || "").split(",")[0].trim();
  const proto = (request.headers.get("x-forwarded-proto") || "https").split(",")[0].trim();
  return !!host && origin === `${proto}://${host}`;
}

function extractRefresh(response: Response): string | null {
  const headers = response.headers.getSetCookie?.() || [];
  const values = headers.length ? headers : [response.headers.get("set-cookie") || ""];
  for (const header of values) {
    const match = header.match(new RegExp(`(?:^|,\\s*)${backendRefreshName}=([^;]+)`));
    if (match) {
      try { return decodeURIComponent(match[1]); } catch { return match[1]; }
    }
  }
  return null;
}

function setAccess(response: NextResponse, token: string, expiresIn: unknown): void {
  const ttl = Math.min(Math.max(Number(expiresIn) || 300, 60), 900);
  response.cookies.set(ACCESS_COOKIE, token, { httpOnly: true, secure: secureCookie, sameSite: "lax", path: "/", maxAge: ttl });
}

function setRefresh(response: NextResponse, value: string, remember: boolean): void {
  response.cookies.set(REFRESH_COOKIE, value, { httpOnly: true, secure: secureCookie, sameSite: "strict", path: "/api/auth", ...(remember ? { maxAge: 60 * 60 * 24 * 30 } : {}) });
  response.cookies.set(REMEMBER_COOKIE, remember ? "1" : "0", { httpOnly: true, secure: secureCookie, sameSite: "strict", path: "/api/auth", ...(remember ? { maxAge: 60 * 60 * 24 * 30 } : {}) });
}

function clearCookies(response: NextResponse): void {
  for (const [name, path] of [[ACCESS_COOKIE, "/"], [REFRESH_COOKIE, "/api/auth"], [MFA_COOKIE, "/api/auth"], [REMEMBER_COOKIE, "/api/auth"]]) {
    response.cookies.set(name, "", { httpOnly: true, secure: secureCookie, sameSite: "lax", path, maxAge: 0 });
  }
}

async function backendPost(path: string, payload: JsonRecord, request: NextRequest, refresh?: string, access?: string): Promise<Response> {
  return fetch(authBackendUrl(path), {
    method: "POST",
    headers: {
      Accept: "application/json", "Content-Type": "application/json", "X-Client-Type": "web",
      ...(refresh ? { Cookie: `${backendRefreshName}=${encodeURIComponent(refresh)}` } : {}),
      ...(access ? { Authorization: `Bearer ${access}` } : {}),
      ...(request.headers.get("user-agent") ? { "User-Agent": request.headers.get("user-agent")! } : {}),
    },
    body: JSON.stringify(payload),
    cache: "no-store",
    signal: AbortSignal.timeout(10000),
  });
}

async function readBody(request: NextRequest): Promise<JsonRecord | null> {
  if (!request.headers.get("content-type")?.startsWith("application/json")) return null;
  const raw = await request.text();
  if (raw.length > 8192) return null;
  try {
    const value: unknown = JSON.parse(raw);
    return value && typeof value === "object" && !Array.isArray(value) ? value as JsonRecord : null;
  } catch { return null; }
}

function field(body: JsonRecord, key: string, max: number): string | null {
  const value = body[key];
  return typeof value === "string" && value.length <= max ? value.trim() : null;
}

function isGoogleTokenForThisSite(token: string): boolean {
  try {
    const parts = token.split(".");
    if (parts.length !== 3) return false;
    const claims = JSON.parse(Buffer.from(parts[1], "base64url").toString("utf8")) as { aud?: unknown; iss?: unknown; exp?: unknown };
    return claims.aud === GOOGLE_WEB_CLIENT_ID
      && (claims.iss === "accounts.google.com" || claims.iss === "https://accounts.google.com")
      && typeof claims.exp === "number" && claims.exp > Date.now() / 1000;
  } catch { return false; }
}

function problem(message: string, status: number): NextResponse {
  return NextResponse.json({ status: false, message }, { status });
}

function backendMessage(body: AuthBody, status: number): NextResponse {
  const verifiedEmail = body.error_code === "email_not_verified" && typeof body.data?.email === "string" ? body.data.email : undefined;
  return NextResponse.json({ status: false, message: typeof body.message === "string" ? body.message.slice(0, 300) : "Permintaan belum berhasil.", error_code: body.error_code, email: verifiedEmail }, { status });
}

function sessionResponse(body: AuthBody, backendResponse: Response, remember: boolean): NextResponse {
  const data = body.data || {};
  const token = typeof data.access_token === "string" ? data.access_token : "";
  const refresh = extractRefresh(backendResponse);
  if (!token || !refresh) return problem("Sesi tidak dapat dibuat. Silakan coba lagi.", 502);
  const user = data.user && typeof data.user === "object" ? data.user as JsonRecord : null;
  const response = NextResponse.json({ status: true, user: user ? { name: user.name, role: user.role } : null });
  setAccess(response, token, data.expires_in);
  setRefresh(response, refresh, remember);
  response.cookies.set(MFA_COOKIE, "", { httpOnly: true, secure: secureCookie, sameSite: "lax", path: "/api/auth", maxAge: 0 });
  return response;
}

export async function GET(request: NextRequest, { params }: Context) {
  const action = (await params).action;
  if (action === "institution-lookup") {
    const code = request.nextUrl.searchParams.get("code")?.trim() || "";
    if (!/^[A-Za-z0-9_-]{1,24}$/.test(code)) return problem("Format kode instansi tidak valid.", 400);
    try {
      const response = await fetch(authBackendUrl(`auth/institution-code/lookup?${new URLSearchParams({ code })}`), { headers: { Accept: "application/json", "X-Client-Type": "web" }, cache: "no-store", signal: AbortSignal.timeout(8000) });
      const body = await response.json() as { status?: boolean; message?: string; data?: { name?: string } };
      return NextResponse.json({ status: response.ok && body.status === true, message: body.message, data: body.status === true ? { name: body.data?.name } : undefined }, { status: response.status });
    } catch { return problem("Pemeriksaan kode instansi sedang tidak tersedia.", 503); }
  }
  if (action !== "session") return problem("Rute tidak tersedia.", 404);
  const token = request.cookies.get(ACCESS_COOKIE)?.value;
  if (!token) return problem("Silakan masuk terlebih dahulu.", 401);
  try {
    const response = await fetch(authBackendUrl("auth/me"), { headers: { Accept: "application/json", Authorization: `Bearer ${token}`, "X-Client-Type": "web" }, cache: "no-store", signal: AbortSignal.timeout(8000) });
    if (!response.ok) return problem("Sesi tidak aktif.", response.status === 401 ? 401 : 503);
    const body = (await response.json()) as { status?: boolean; data?: { user?: JsonRecord } };
    const user = body.data?.user;
    return body.status === true && user ? NextResponse.json({ status: true, user: { name: user.name, role: user.role } }) : problem("Sesi tidak aktif.", 401);
  } catch { return problem("Layanan autentikasi sedang tidak tersedia.", 503); }
}

export async function POST(request: NextRequest, { params }: Context) {
  const action = (await params).action;
  if (!["login", "register", "social", "verify-email", "resend-verification", "mfa-verify", "refresh", "logout", "forgot-password", "reset-password"].includes(action)) return problem("Rute tidak tersedia.", 404);
  if (!sameOrigin(request)) return problem("Permintaan lintas situs ditolak.", 403);
  const body = await readBody(request);
  if (!body) return problem("Data permintaan tidak valid.", 400);

  const payload: JsonRecord = {};
  let path = `auth/${action}`;
  if (action === "login") {
    const email = field(body, "email", 150);
    const password = typeof body.password === "string" && body.password.length <= 1024 ? body.password : null;
    if (!email || !password) return problem("Email/username dan kata sandi wajib diisi.", 400);
    payload.email = email; payload.password = password;
  } else if (action === "social") {
    const idToken = field(body, "id_token", 8192);
    if (body.provider !== "google" || !idToken || !isGoogleTokenForThisSite(idToken)) return problem("Token Google tidak valid.", 400);
    payload.provider = "google"; payload.id_token = idToken;
  } else if (action === "register") {
    const name = field(body, "name", 100), username = field(body, "username", 50), email = field(body, "email", 150), password = typeof body.password === "string" && body.password.length <= 1024 ? body.password : null;
    if (!name || !username || !email || !password || password.length < 8) return problem("Lengkapi nama, username, email, dan kata sandi minimal 8 karakter.", 400);
    payload.name = name; payload.username = username; payload.email = email; payload.password = password;
    const referral = field(body, "referral_code", 24), institution = field(body, "institution_code", 24);
    if (referral) payload.referral_code = referral;
    if (institution) payload.institution_code = institution;
  } else if (action === "verify-email") {
    const email = field(body, "email", 150), code = field(body, "code", 6);
    if (!email || !code || !/^\d{6}$/.test(code)) return problem("Masukkan email dan kode verifikasi 6 digit.", 400);
    payload.email = email; payload.code = code;
  } else if (action === "resend-verification") {
    const email = field(body, "email", 150);
    if (!email) return problem("Masukkan alamat email Anda.", 400);
    payload.email = email;
  } else if (action === "mfa-verify") {
    const token = request.cookies.get(MFA_COOKIE)?.value;
    const code = field(body, "code", 20);
    if (!token || !code || code.length < 6) return problem("Sesi 2FA tidak tersedia. Silakan masuk kembali.", 401);
    payload.mfa_token = token; payload.code = code;
    path = "auth/mfa/verify";
  } else if (action === "forgot-password") {
    const email = field(body, "email", 150);
    if (!email) return problem("Masukkan alamat email Anda.", 400);
    payload.email = email;
  } else if (action === "reset-password") {
    const email = field(body, "email", 150), code = field(body, "code", 6);
    const password = typeof body.password === "string" && body.password.length <= 1024 ? body.password : null;
    const confirmation = typeof body.password_confirmation === "string" && body.password_confirmation.length <= 1024 ? body.password_confirmation : null;
    if (!email || !code || !/^\d{6}$/.test(code) || !password || password.length < 8 || password !== confirmation) return problem("Periksa email, kode enam digit, dan konfirmasi kata sandi baru.", 400);
    payload.email = email; payload.code = code; payload.password = password; payload.password_confirmation = confirmation;
  }
  if (action === "login" || action === "register" || action === "forgot-password") {
    const turnstile = field(body, "cf_turnstile_token", 2048);
    if (turnstile) payload.cf_turnstile_token = turnstile;
  }

  const refresh = request.cookies.get(REFRESH_COOKIE)?.value;
  const access = request.cookies.get(ACCESS_COOKIE)?.value;
  if (action === "refresh" && !refresh) return problem("Sesi tidak aktif.", 401);

  try {
    let backendResponse = await backendPost(path, payload, request, refresh, access);
    if (action === "logout" && backendResponse.status === 401 && refresh) {
      const rotated = await backendPost("auth/refresh", {}, request, refresh);
      if (rotated.ok) {
        const rotatedBody = await rotated.json() as AuthBody;
        const freshToken = rotatedBody.data?.access_token;
        const freshRefresh = extractRefresh(rotated);
        if (typeof freshToken === "string" && freshRefresh) backendResponse = await backendPost("auth/logout", {}, request, freshRefresh, freshToken);
      }
    }
    const result = await backendResponse.json() as AuthBody;
    if (action === "logout") {
      const response = NextResponse.json({ status: backendResponse.ok && result.status !== false });
      clearCookies(response);
      return response;
    }
    if (!backendResponse.ok || result.status === false) {
      const response = backendMessage(result, backendResponse.status);
      if (action === "refresh" && backendResponse.status === 401) clearCookies(response);
      return response;
    }
    if (["login", "social"].includes(action) && (result.requires_2fa === true || result.data?.requires_2fa === true)) {
      const mfaToken = result.data?.mfa_token;
      if (typeof mfaToken !== "string" || mfaToken.length > 4096) return problem("Sesi 2FA tidak valid.", 502);
      const response = NextResponse.json({ status: true, requires_2fa: true, message: result.message });
      response.cookies.set(MFA_COOKIE, mfaToken, { httpOnly: true, secure: secureCookie, sameSite: "strict", path: "/api/auth", maxAge: 300 });
      response.cookies.set(REMEMBER_COOKIE, body.remember === true ? "1" : "0", { httpOnly: true, secure: secureCookie, sameSite: "strict", path: "/api/auth", maxAge: 300 });
      return response;
    }
    if (["login", "social", "mfa-verify", "refresh"].includes(action)) return sessionResponse(result, backendResponse, action === "login" || action === "social" ? body.remember === true : request.cookies.get(REMEMBER_COOKIE)?.value === "1");
    return NextResponse.json({ status: true, message: result.message || "Berhasil." });
  } catch {
    if (action === "logout") {
      const response = NextResponse.json({ status: false, message: "Sesi lokal ditutup. Logout server belum dapat dikonfirmasi." }, { status: 503 });
      clearCookies(response);
      return response;
    }
    return problem("Layanan autentikasi sedang tidak tersedia. Silakan coba lagi.", 503);
  }
}
