import { cookies } from "next/headers";
import { NextRequest, NextResponse } from "next/server";
import { ACCESS_COOKIE, authBackendUrl } from "@/lib/auth-server";

type JsonRecord = Record<string, unknown>;

function sameOrigin(request: NextRequest): boolean {
  const origin = request.headers.get("origin");
  if (!origin) return false;
  if (origin === request.nextUrl.origin) return true;
  const host = (request.headers.get("x-forwarded-host") || request.headers.get("host") || "").split(",")[0].trim();
  const proto = (request.headers.get("x-forwarded-proto") || "https").split(",")[0].trim();
  return !!host && origin === `${proto}://${host}`;
}

function problem(message: string, status: number): NextResponse {
  return NextResponse.json({ status: false, message }, { status });
}

async function readBody(request: NextRequest): Promise<JsonRecord | null> {
  if (!request.headers.get("content-type")?.startsWith("application/json")) return null;
  const raw = await request.text();
  if (raw.length > 4096) return null;
  try {
    const parsed: unknown = JSON.parse(raw);
    return parsed && typeof parsed === "object" && !Array.isArray(parsed) ? (parsed as JsonRecord) : null;
  } catch {
    return null;
  }
}

async function forward(method: string, path: string, token: string, payload?: JsonRecord): Promise<NextResponse> {
  try {
    const response = await fetch(authBackendUrl(path), {
      method,
      headers: {
        Accept: "application/json",
        "X-Client-Type": "web",
        Authorization: `Bearer ${token}`,
        ...(payload ? { "Content-Type": "application/json" } : {}),
      },
      ...(payload ? { body: JSON.stringify(payload) } : {}),
      cache: "no-store",
      signal: AbortSignal.timeout(10000),
    });
    const text = await response.text();
    try {
      const json = JSON.parse(text) as unknown;
      return NextResponse.json(json, { status: response.status });
    } catch {
      return problem("Respons layanan afiliasi tidak valid.", 502);
    }
  } catch {
    return problem("Layanan afiliasi sedang tidak terjangkau.", 503);
  }
}

export async function GET(request: NextRequest) {
  const token = (await cookies()).get(ACCESS_COOKIE)?.value;
  if (!token) return problem("Sesi tidak ditemukan.", 401);

  const page = Math.max(1, Number(request.nextUrl.searchParams.get("page") || 1) || 1);
  return forward("GET", `institutions/affiliates?page=${page}&per_page=10`, token);
}

export async function POST(request: NextRequest) {
  if (!sameOrigin(request)) return problem("Permintaan tidak diizinkan.", 403);
  const token = (await cookies()).get(ACCESS_COOKIE)?.value;
  if (!token) return problem("Sesi tidak ditemukan.", 401);

  const body = await readBody(request);
  if (!body) return problem("Payload permintaan tidak valid.", 400);

  if (body.action === "unlink") {
    return forward("POST", "profile/affiliation/unlink", token, {});
  }

  const code = typeof body.institution_code === "string" ? body.institution_code.trim() : "";
  if (!code || code.length > 24 || !/^[A-Za-z0-9\-_]+$/.test(code)) {
    return problem("Format kode institusi atau corporate tidak valid.", 422);
  }

  return forward("POST", "profile/affiliation/link", token, { institution_code: code });
}

export async function PUT(request: NextRequest) {
  if (!sameOrigin(request)) return problem("Permintaan tidak diizinkan.", 403);
  const token = (await cookies()).get(ACCESS_COOKIE)?.value;
  if (!token) return problem("Sesi tidak ditemukan.", 401);

  const body = await readBody(request);
  if (!body || typeof body.allow_member_unlink !== "boolean") {
    return problem("Nilai kebijakan pelepasan tautan tidak valid.", 422);
  }

  return forward("PUT", "institutions/affiliation-policy", token, {
    allow_member_unlink: body.allow_member_unlink,
  });
}

export async function PATCH(request: NextRequest) {
  if (!sameOrigin(request)) return problem("Permintaan tidak diizinkan.", 403);
  const token = (await cookies()).get(ACCESS_COOKIE)?.value;
  if (!token) return problem("Sesi tidak ditemukan.", 401);

  const body = await readBody(request);
  const memberId = typeof body?.member_id === "string" ? body.member_id.trim() : "";
  if (!memberId || !/^[A-Za-z0-9\-]{8,64}$/.test(memberId)) {
    return problem("ID anggota tidak valid.", 422);
  }
  const allow = body?.allow_self_unlink;
  if (allow !== null && typeof allow !== "boolean") {
    return problem("Nilai kebijakan anggota tidak valid.", 422);
  }

  return forward("PATCH", `institutions/affiliates/${encodeURIComponent(memberId)}/unlink-policy`, token, {
    allow_self_unlink: allow,
  });
}

export async function DELETE(request: NextRequest) {
  if (!sameOrigin(request)) return problem("Permintaan tidak diizinkan.", 403);
  const token = (await cookies()).get(ACCESS_COOKIE)?.value;
  if (!token) return problem("Sesi tidak ditemukan.", 401);

  const memberId = request.nextUrl.searchParams.get("member_id")?.trim() || "";
  if (!memberId || !/^[A-Za-z0-9\-]{8,64}$/.test(memberId)) {
    return problem("ID anggota tidak valid.", 422);
  }

  return forward("DELETE", `institutions/affiliates/${encodeURIComponent(memberId)}`, token);
}
