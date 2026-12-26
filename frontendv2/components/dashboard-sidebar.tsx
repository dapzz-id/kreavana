"use client";

import Image from "next/image";
import Link from "next/link";
import { usePathname } from "next/navigation";
import type { Account } from "@/lib/auth-server";
import { canApply, canExploreOpportunities, performerRole, roleLabel } from "@/lib/dashboard-role";

function NavIcon({ name }: { name: "home" | "compass" | "people" | "work" | "link" | "calendar" | "wallet" | "star" | "bell" | "chat" }) {
  const path = name === "home" ? <><path d="m3 10 9-7 9 7v10H3z" /><path d="M9 20v-7h6v7" /></>
    : name === "chat" ? <path d="M4 4h16v13H9l-5 4zM8 9h8m-8 4h5" />
    : name === "bell" ? <path d="M6 10a6 6 0 1 1 12 0v4l2 3H4l2-3zm4 10h4" />
    : name === "star" ? <path d="M12 3l3 6 6.5 1-4.8 4.6 1.2 6.4-5.9-3.1L6.1 21l1.2-6.4L2.5 10 9 9z" />
    : name === "wallet" ? <><rect x="3" y="6" width="18" height="14" rx="3" /><path d="M4 7l12-4v3m5 5h-6v4h6" /></>
    : name === "calendar" ? <><rect x="3" y="5" width="18" height="16" rx="3" /><path d="M7 3v4m10-4v4M3 10h18M7 15h3m4 0h3" /></>
    : name === "compass" ? <><circle cx="12" cy="12" r="9" /><path d="m15.5 8.5-2 5-5 2 2-5z" /></>
    : name === "people" ? <><circle cx="9" cy="8" r="3" /><path d="M3 20v-2a6 6 0 0 1 12 0v2M16 5a3 3 0 0 1 0 6m2 3a5 5 0 0 1 3 5v1" /></>
    : name === "link" ? <><path d="M10 13a5 5 0 0 0 7.54.54l3-3a5 5 0 0 0-7.07-7.07l-1.72 1.71" /><path d="M14 11a5 5 0 0 0-7.54-.54l-3 3a5 5 0 0 0 7.07 7.07l1.71-1.71" /></>
    : <><rect x="3" y="7" width="18" height="13" rx="2" /><path d="M8 7V5a2 2 0 0 1 2-2h4a2 2 0 0 1 2 2v2M3 12h18" /></>;
  return <svg aria-hidden="true" width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.7" strokeLinecap="round" strokeLinejoin="round">{path}</svg>;
}

export function DashboardSidebar({ account }: { account: Account }) {
  const performer = performerRole(account);
  const pathname = usePathname();
  const active = pathname.startsWith("/dashboard/chat") ? "chat"
    : pathname.startsWith("/dashboard/notifikasi") ? "alerts"
    : pathname.startsWith("/dashboard/ulasan") ? "reviews"
    : pathname.startsWith("/dashboard/dompet") ? "wallet"
    : pathname.startsWith("/dashboard/proyek") ? "projects"
    : pathname.startsWith("/dashboard/lamaran") ? "applications"
    : pathname.startsWith("/dashboard/booking") ? "booking"
    : pathname.startsWith("/dashboard/portofolio") ? "portfolio"
    : pathname.startsWith("/dashboard/kalender") ? "calendar"
    : pathname.startsWith("/dashboard/profil-profesional") ? "profile"
    : pathname.startsWith("/dashboard/paket-layanan") ? "services"
    : pathname.startsWith("/dashboard/rekomendasi-peluang") ? "opportunities"
    : pathname.startsWith("/dashboard/afiliasi") ? "affiliation" : "overview";
  const showOpportunities = canExploreOpportunities(account) && (account.permissions?.includes("view_opportunities") ?? !performer);
  return <aside className="dash-sidebar">
    <Link className="dash-brand" href="/dashboard"><Image src="/kreavana-logo.png" alt="" width={38} height={38} /><strong>Kreavana</strong></Link>
    <div className="dash-sidebar-body">
      <p className="dash-nav-caption">{performer ? performer.label.toUpperCase() : "RUANG KERJA"}</p>
      <nav className="dash-nav" aria-label="Navigasi dashboard">
        <Link className={active === "overview" ? "active" : ""} href="/dashboard"><NavIcon name="home" /> Beranda</Link>
        {performer && account.permissions?.includes("view_dashboard") && <>
          {account.permissions.includes("use_chat") && <Link className={active === "chat" ? "active" : ""} href="/dashboard/chat" prefetch={false}><NavIcon name="chat" /> Chat</Link>}
          <Link className={active === "alerts" ? "active" : ""} href="/dashboard/notifikasi" prefetch={false}><NavIcon name="bell" /> Notifikasi</Link>
          {account.permissions.includes("manage_own_profile") && <>
            <Link className={active === "wallet" ? "active" : ""} href="/dashboard/dompet" prefetch={false}><NavIcon name="wallet" /> Pendapatan &amp; dompet</Link>
            <Link className={active === "calendar" ? "active" : ""} href="/dashboard/kalender"><NavIcon name="calendar" /> Kalender &amp; jadwal</Link>
            <Link className={active === "profile" ? "active" : ""} href="/dashboard/profil-profesional"><NavIcon name="people" /> Profil profesional</Link>
            <Link className={active === "services" ? "active" : ""} href="/dashboard/paket-layanan"><NavIcon name="work" /> Paket &amp; tarif</Link>
          </>}
          {account.permissions.includes("manage_own_profile") && <Link className={active === "booking" ? "active" : ""} href="/dashboard/booking"><NavIcon name="work" /> Booking &amp; kontrak</Link>}
          {canApply(account) && <Link className={active === "reviews" ? "active" : ""} href="/dashboard/ulasan" prefetch={false}><NavIcon name="star" /> Ulasan &amp; reputasi</Link>}
          {canApply(account) && <Link className={active === "projects" ? "active" : ""} href="/dashboard/proyek"><NavIcon name="work" /> Proyek berjalan</Link>}
          {canApply(account) ? <Link className={active === "applications" ? "active" : ""} href="/dashboard/lamaran"><NavIcon name="people" /> Lamaran &amp; penawaran</Link> : <Link href="/dashboard#lamaran"><NavIcon name="people" /> Lamaran saya</Link>}
          {account.permissions.includes("manage_own_profile") && <Link className={active === "portfolio" ? "active" : ""} href="/dashboard/portofolio"><NavIcon name="work" /> Portofolio</Link>}
        </>}
        {showOpportunities && <Link className={active === "opportunities" ? "active" : ""} href="/dashboard/rekomendasi-peluang"><NavIcon name="compass" /> Rekomendasi peluang</Link>}
        <Link className={active === "affiliation" ? "active" : ""} href="/dashboard/afiliasi"><NavIcon name="link" /> Afiliasi &amp; Reputasi</Link>
        <Link href="/kreator"><NavIcon name="people" /> Temukan kreator</Link>
        <Link href="/marketplace-karya"><NavIcon name="work" /> Marketplace karya</Link>
      </nav>
      <p className="dash-nav-caption dash-nav-caption-second">AKUN</p>
      <div className="dash-profile"><span className="dash-avatar">{account.name?.slice(0, 1).toUpperCase()}</span><span><strong>{account.name}</strong><small>{roleLabel(account)}</small></span></div>
    </div>
    <Link className="dash-site-link" href="/">← Kembali ke situs</Link>
  </aside>;
}
