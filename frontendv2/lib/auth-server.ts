import { cookies } from "next/headers";
import { notFound, redirect } from "next/navigation";

export const ACCESS_COOKIE = "kv_access";
export const REFRESH_COOKIE = "kv_refresh";
export const MFA_COOKIE = "kv_mfa";

export type AffiliatedOrganization = { id: string; name: string; username?: string; avatar_url?: string | null; institution_code?: string | null; organization_type?: string | null };
export type AffiliationUnlinkPolicy = { can_unlink: boolean; is_sub_account: boolean; policy_source?: string | null; reason?: string | null };
export type Account = {
  id: string | number;
  name: string;
  username?: string;
  role?: string;
  sub_role?: string | null;
  permissions?: string[];
  institution_code?: string | null;
  affiliated_institution_id?: string | null;
  affiliated_institution?: AffiliatedOrganization | null;
  affiliation_unlink_policy?: AffiliationUnlinkPolicy | null;
  allow_member_unlink?: boolean | null;
  is_institution_sub_account?: boolean;
};
type MeResponse = { status?: boolean; data?: { user?: Account } };

export function authBackendUrl(path: string): URL {
  const base = new URL(process.env.API_BASE_URL || "http://127.0.0.1:8000/api");
  if (!(["http:", "https:"].includes(base.protocol))) throw new Error("API_BASE_URL tidak valid");
  return new URL(`${base.pathname.replace(/\/$/, "")}/${path.replace(/^\//, "")}`, base.origin);
}

export function loginDestination(destination: string): string {
  return `/masuk?next=${encodeURIComponent(destination)}`;
}

export function safeDestination(value: string | null | undefined): string {
  if (!value || !value.startsWith("/") || value.startsWith("//") || /[\\\x00-\x1f]/.test(value)) return "/";
  try {
    const url = new URL(value, "http://kreavana.local");
    if (url.origin !== "http://kreavana.local") return "/";
    if (url.pathname !== "/" && !["/dashboard", "/peluang-proyek", "/kreator", "/marketplace-karya"].some((path) => url.pathname === path || url.pathname.startsWith(`${path}/`))) return "/dashboard";
    return `${url.pathname}${url.search}`;
  } catch {
    return "/";
  }
}

export async function accountGet<T>(path: string): Promise<T | null> {
  const token = (await cookies()).get(ACCESS_COOKIE)?.value;
  if (!token) return null;
  try {
    const response = await fetch(authBackendUrl(path), {
      headers: { Accept: "application/json", Authorization: `Bearer ${token}`, "X-Client-Type": "web" },
      cache: "no-store", signal: AbortSignal.timeout(8000),
    });
    if (!response.ok) return null;
    const body = await response.json() as { status?: boolean; data?: T };
    return body.status === true ? body.data ?? null : null;
  } catch { return null; }
}

export async function requireAccount(destination: string, restrictOpportunity = false): Promise<Account> {
  const token = (await cookies()).get(ACCESS_COOKIE)?.value;
  if (!token) redirect(loginDestination(destination));

  let response: Response;
  try {
    response = await fetch(authBackendUrl("auth/me"), {
      headers: { Accept: "application/json", Authorization: `Bearer ${token}`, "X-Client-Type": "web" },
      cache: "no-store",
      signal: AbortSignal.timeout(8000),
    });
  } catch {
    throw new Error("Layanan autentikasi sedang tidak tersedia.");
  }
  if (response.status === 401) redirect(loginDestination(destination));
  if (!response.ok) throw new Error("Sesi tidak dapat diperiksa saat ini.");
  const body = (await response.json()) as MeResponse;
  const user = body.data?.user;
  if (body.status !== true || !user?.id) redirect(loginDestination(destination));

  if (restrictOpportunity) {
    const role = String(user.role || "").toLowerCase();
    const subRole = String(user.sub_role || "").toLowerCase();
    if (["corporate", "institution", "school"].includes(role) || ["corporate", "institution", "school", "sekolah", "kampus", "smk", "universitas", "education", "institusi"].includes(subRole)) notFound();
  }
  return user;
}
