import Link from "next/link";

export function Brand() {
  return <Link className="brand" href="/" aria-label="Kreavana, kembali ke beranda">
    <span className="brand-symbol" aria-hidden="true"><svg viewBox="0 0 48 48" fill="none"><path d="M7 7h8v34H7zM21 7h8v13L40 7h7L32 24l15 17h-9L29 31v10h-8V7Z" fill="white"/><path d="M11 38h32" stroke="white" strokeWidth="2"/></svg></span>
    <span className="brand-wordmark"><strong>KREAVANA</strong><small>Ekosistem Peluang Industri Kreatif Indonesia</small></span>
  </Link>;
}
