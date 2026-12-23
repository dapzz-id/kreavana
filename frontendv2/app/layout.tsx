import type { Metadata } from "next";
import { SiteHeader } from "@/components/site-header";
import { SiteFooter } from "@/components/site-footer";
import "./globals.css";
import "./home.css";
import "./catalog.css";
import "./auth.css";
import "./dashboard.css";
import "leaflet/dist/leaflet.css";

export const metadata: Metadata = {
  title: { default: "Kreavana — Ruang untuk karya yang berarti", template: "%s — Kreavana" },
  description: "Temukan kreator, peluang proyek, dan karya kreatif dari seluruh Indonesia di Kreavana.",
  icons: { icon: "/kreavana-logo.png" }
};

export default function RootLayout({ children }: Readonly<{ children: React.ReactNode }>) {
  return <html lang="id"><body><SiteHeader /><main>{children}</main><SiteFooter /></body></html>;
}
