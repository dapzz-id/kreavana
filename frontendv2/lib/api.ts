export type MarketplaceItem = {
  id: string | number;
  title: string;
  description?: string | null;
  category?: string | null;
  price?: number | string | null;
  type?: string | null;
  image_url?: string | null;
  rating?: number | string | null;
  user?: { name?: string | null } | null;
  media?: { file_path?: string | null }[];
};

export type Opportunity = {
  id: string | number;
  title: string;
  description?: string | null;
  type?: string | null;
  location?: string | null;
  latitude?: number | null;
  longitude?: number | null;
  budget_range?: string | null;
  poster_url?: string | null;
  banner_url?: string | null;
  event_date?: string | null;
  event_start_date?: string | null;
  created_at?: string | null;
  poster?: { name?: string | null } | null;
};

export type Creator = {
  id: string | number;
  name: string;
  username?: string | null;
  cover_url?: string | null;
  avatar_url?: string | null;
  category?: string | null;
  sub_role?: string | null;
  location?: string | null;
  starting_price?: string | number | null;
  rating?: number | null;
  portfolio_count?: number | null;
};

type Envelope<T> = { status?: boolean; data?: T; meta?: { current_page?: number; last_page?: number; total?: number } };
export type Page<T> = { data: T[]; current_page: number; last_page: number; total: number };

const apiBase = process.env.API_BASE_URL ?? "http://127.0.0.1:8000/api";

export async function apiGetEnvelope<T>(path: string, params?: Record<string, string | number | undefined>): Promise<Envelope<T> | null> {
  const url = new URL(`${apiBase.replace(/\/$/, "")}/${path.replace(/^\//, "")}`);
  for (const [key, value] of Object.entries(params ?? {})) {
    if (value !== undefined && value !== "") url.searchParams.set(key, String(value));
  }
  try {
    const response = await fetch(url, { headers: { Accept: "application/json", "X-Client-Type": "web" }, next: { revalidate: 60 } });
    if (!response.ok) return null;
    const body = (await response.json()) as Envelope<T>;
    return body.status === false ? null : body;
  } catch {
    return null;
  }
}

export async function apiGet<T>(path: string, params?: Record<string, string | number | undefined>): Promise<T | null> {
  return (await apiGetEnvelope<T>(path, params))?.data ?? null;
}

export function asPage<T>(value: Page<T> | null): Page<T> {
  return value && Array.isArray(value.data) ? value : { data: [], current_page: 1, last_page: 1, total: 0 };
}

export function assetUrl(value?: string | null): string | null {
  if (!value) return null;
  try {
    const base = new URL(apiBase);
    const url = new URL(value, `${base.origin}/`);
    return url.protocol === "https:" || url.protocol === "http:" ? url.href : null;
  } catch {
    return null;
  }
}

export function rupiah(value?: number | string | null): string | null {
  if (value === null || value === undefined || value === "") return null;
  const number = Number(value);
  return Number.isFinite(number) ? new Intl.NumberFormat("id-ID", { style: "currency", currency: "IDR", maximumFractionDigits: 0 }).format(number) : null;
}
