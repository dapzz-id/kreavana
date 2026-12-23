import Link from "next/link";

export function Pagination({ pathname, page, lastPage, params }: { pathname: string; page: number; lastPage: number; params: Record<string, string | undefined> }) {
  if (lastPage <= 1) return null;
  const href = (nextPage: number) => `${pathname}?${new URLSearchParams(Object.entries({ ...params, page: String(nextPage) }).filter((entry): entry is [string, string] => Boolean(entry[1]))).toString()}`;
  return <nav className="pagination" aria-label="Halaman hasil">
    {page > 1 ? <Link href={href(page - 1)}>← Sebelumnya</Link> : <span />}
    <span>Halaman {page} dari {lastPage}</span>
    {page < lastPage ? <Link href={href(page + 1)}>Berikutnya →</Link> : <span />}
  </nav>;
}
