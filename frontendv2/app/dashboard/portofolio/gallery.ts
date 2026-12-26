import type { Work } from "./portfolio";

export type Query = Record<string, string | string[] | undefined>;
const pageSize = 6;
const field = (value: Query[string]) => typeof value === "string" ? value.trim().slice(0, 100) : "";
const lower = (value: string) => value.toLocaleLowerCase("id-ID");

export function gallery(works: Work[], query: Query) {
  const q = field(query.q);
  const category = field(query.category);
  const cover = query.cover === "with" || query.cover === "without" ? query.cover : "";
  const sort = query.sort === "recent" || query.sort === "title" ? query.sort : "";
  const categories = new Set<string>();
  let photos = 0;
  const needle = lower(q);
  const results = works.filter(work => {
    const label = work.category?.trim();
    if (label) categories.add(label);
    if (work.image_url) photos++;
    if (category && label !== category) return false;
    if (cover && Boolean(work.image_url) !== (cover === "with")) return false;
    return !needle || [work.title, label, work.location, work.description]
      .some(value => value && lower(value).includes(needle));
  });
  if (sort === "recent") results.sort((a,b) => (b.event_date || "").localeCompare(a.event_date || ""));
  if (sort === "title") results.sort((a,b) => a.title.localeCompare(b.title, "id-ID"));
  const pages = Math.max(1, Math.ceil(results.length / pageSize));
  const requested = Number(field(query.page));
  const page = Number.isSafeInteger(requested) ? Math.min(pages, Math.max(1, requested)) : 1;
  const params = { q, category, cover, sort };
  function suffix(index: number) {
    const search = new URLSearchParams();
    for (const [name, value] of Object.entries(params)) if (value) search.set(name, value);
    if (index >= pageSize) search.set("page", String(1 + Math.floor(index / pageSize)));
    return search.size ? "?" + search : "";
  }
  const start = (page - 1) * pageSize;
  return { results, photos, categories: [...categories].sort((a,b) => a.localeCompare(b,"id-ID")),
    params, page, pages, suffix, start, items: results.slice(start, start + pageSize) };
}

export function eventDate(date?: string | null) {
  if (!date) return "";
  const day = new Date(date.slice(0,10));
  return Number.isFinite(day.valueOf()) ? day.toLocaleDateString("id-ID", { dateStyle: "long", timeZone: "UTC" }) : "";
}
