import Link from "next/link";

export function Brand() {
  return <Link className="brand" href="/" aria-label="Kreavana, kembali ke beranda">
    <span className="brand-symbol" aria-hidden="true"><svg viewBox="0 0 48 48" fill="none"><path d="M5 5h7v38H5zM19 5h8v15L40 5h8L30 24l18 19H38L27 31v12h-8V5Z" fill="currentColor"/><path d="M8 39h34" stroke="#b49c70" strokeWidth="2"/></svg></span>
    <span>kreavana<span className="brand-period">.</span></span>
  </Link>;
}
