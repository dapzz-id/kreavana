"use client";

import { Children, useState, type ReactNode } from "react";

export function PerformerList({ children, label }: { children: ReactNode; label: string }) {
  const rows = Children.toArray(children);
  const [index, setIndex] = useState(0);
  const pages = Math.ceil(rows.length / 3);
  const page = Math.min(index, pages - 1);
  return <>
    <ul>{rows.slice(page * 3, page * 3 + 3)}</ul>
    {pages > 1 && <nav aria-label={label}>
      <button disabled={page === 0} onClick={() => setIndex(page - 1)}>← Sebelumnya</button>
      <span aria-live="polite">{page + 1} / {pages}</span>
      <button disabled={page + 1 === pages} onClick={() => setIndex(page + 1)}>Berikutnya →</button>
    </nav>}
  </>;
}
