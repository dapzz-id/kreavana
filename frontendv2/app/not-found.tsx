import Link from "next/link";

export default function NotFound() {
  return <div className="shell not-found"><p className="eyebrow">404 / TIDAK DITEMUKAN</p><h1>Halaman ini belum<br/><em>ada di sini.</em></h1><p>Periksa kembali alamat yang Anda buka atau jelajahi halaman utama.</p><Link className="button button-dark" href="/">Kembali ke beranda ↗</Link></div>;
}
