import Link from "next/link";
import Image from "next/image";

export function Brand() {
  return <Link className="brand" href="/" aria-label="Kreavana, kembali ke beranda">
    <span className="brand-symbol" aria-hidden="true"><Image src="/kreavana-logo.png" alt="" width={640} height={640} priority /></span>
    <span className="brand-wordmark"><strong>KREAVANA</strong><small>Ekosistem Peluang Industri Kreatif Indonesia</small></span>
  </Link>;
}
