"use client";

import Link from "next/link";
import { useEffect, useMemo, useRef, useState } from "react";
import type { Opportunity } from "@/lib/api";

export function OpportunityMap({ items }: { items: Opportunity[] }) {
  const [city, setCity] = useState("");
  const [selectedId, setSelectedId] = useState<string | null>(null);
  const mapNode = useRef<HTMLDivElement>(null);
  const mapInstance = useRef<import("leaflet").Map | null>(null);
  const cities = useMemo(() => [...new Set(items.map((item) => item.location?.trim()).filter((value): value is string => !!value))].sort((a, b) => a.localeCompare(b, "id")), [items]);
  const filtered = useMemo(() => items.filter((item) => !city || item.location?.trim() === city), [items, city]);
  const active = filtered.find((item) => String(item.id) === selectedId) || filtered[0];

  useEffect(() => {
    if (!mapNode.current) return;
    let cancelled = false;
    let localMap: import("leaflet").Map | null = null;
    import("leaflet").then((leaflet) => {
      if (cancelled || !mapNode.current) return;
      const first = filtered[0];
      const center: [number, number] = first?.latitude != null && first?.longitude != null ? [first.latitude, first.longitude] : [-2.5, 118];
      localMap = leaflet.map(mapNode.current, { zoomControl: false, scrollWheelZoom: false }).setView(center, first ? 11 : 5);
      mapInstance.current = localMap;
      leaflet.tileLayer("https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png", { attribution: '&copy; <a href="https://www.openstreetmap.org/copyright">OpenStreetMap</a> contributors', maxZoom: 18 }).addTo(localMap);
      leaflet.control.zoom({ position: "topright" }).addTo(localMap);
      const bounds: [number, number][] = [];
      for (const item of filtered) {
        if (item.latitude == null || item.longitude == null || !Number.isFinite(item.latitude) || !Number.isFinite(item.longitude)) continue;
        const position: [number, number] = [item.latitude, item.longitude];
        bounds.push(position);
        const marker = leaflet.marker(position, { icon: leaflet.divIcon({ className: "dash-map-marker", html: "<span></span>", iconSize: [30, 38], iconAnchor: [15, 37] }) }).addTo(localMap);
        const popup = document.createElement("div");
        const title = document.createElement("strong"); title.textContent = item.title;
        const location = document.createElement("small"); location.textContent = item.location || "Lokasi peluang";
        const link = document.createElement("a"); link.href = `/peluang-proyek/${encodeURIComponent(String(item.id))}`; link.textContent = "Lihat detail ↗";
        popup.className = "dash-map-popup"; popup.append(title, location, link);
        marker.bindPopup(popup);
        marker.on("click", () => setSelectedId(String(item.id)));
      }
      if (bounds.length > 1) localMap.fitBounds(bounds, { padding: [48, 48], maxZoom: 11 });
    });
    return () => { cancelled = true; localMap?.remove(); mapInstance.current = null; };
  }, [filtered]);

  useEffect(() => {
    if (active?.latitude != null && active?.longitude != null) mapInstance.current?.panTo([active.latitude, active.longitude]);
  }, [active]);

  return <div className="dash-discovery">
    <div className="dash-map-toolbar"><div><span className="dash-eyebrow">CONTENT OPPORTUNITY MAP</span><h1>Peluang lokasi</h1><p>Temukan tempat dan proyek kreatif yang sedang dibuka.</p></div><span className="dash-count">{filtered.length} lokasi</span></div>
    <div className="dash-map-filters"><label htmlFor="dash-city">Kota atau wilayah</label><select id="dash-city" value={city} onChange={(event) => { setCity(event.target.value); setSelectedId(null); }}><option value="">Semua lokasi</option>{cities.map((value) => <option key={value} value={value}>{value}</option>)}</select><span>Data peluang aktif dari Kreavana</span></div>
    <div className="dash-map-grid"><div className="dash-map-list"><div className="dash-list-heading"><strong>Rekomendasi lokasi</strong><span>{filtered.length} hasil</span></div>{filtered.length ? filtered.map((item) => <article className={`dash-location-card ${String(active?.id) === String(item.id) ? "selected" : ""}`} key={item.id}><button type="button" onClick={() => setSelectedId(String(item.id))}><span className="dash-location-tag">{item.type === "project" ? "PROYEK" : "LOKASI"}</span><strong>{item.title}</strong><span>{item.location || "Lokasi belum dicantumkan"}</span></button><div className="dash-location-card-bottom"><span>{item.budget_range || "Lihat rincian peluang"}</span><Link href={`/peluang-proyek/${encodeURIComponent(String(item.id))}`}>Detail ↗</Link></div></article>) : <p className="dash-empty">Belum ada peluang lokasi untuk filter ini.</p>}</div><div className="dash-map-wrap"><div ref={mapNode} className="dash-map-canvas" aria-label="Peta lokasi peluang" />{!filtered.length && <div className="dash-map-empty">Peta akan menampilkan penanda saat ada peluang dengan koordinat lokasi.</div>}</div></div>
  </div>;
}
