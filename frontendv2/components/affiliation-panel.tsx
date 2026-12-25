"use client";

import { useState } from "react";
import { useRouter } from "next/navigation";
import type { Account } from "@/lib/auth-server";

export type AffiliateMember = {
  id: string;
  name: string;
  username: string;
  role: string;
  sub_role?: string | null;
  affiliated_at?: string | null;
  is_sub_account: boolean;
  allow_self_unlink: boolean;
  allow_self_unlink_override: boolean | null;
  total_reviews: number;
  average_rating: number;
  completed_projects: number;
};

export type ReputationSummary = {
  institution_id: string;
  institution_name: string;
  institution_code?: string | null;
  organization_type: string;
  average_rating: number;
  total_reviews: number;
  total_members: number;
  rated_members_count: number;
  completed_projects_count: number;
};

export type AffiliatesPageData = {
  institution_code?: string | null;
  organization_type?: string;
  allow_member_unlink: boolean;
  items: AffiliateMember[];
  pagination: { current_page: number; last_page: number; per_page: number; total: number };
};

const orgTypeLabel: Record<string, string> = {
  corporate: "Corporate / Perusahaan",
  institution: "Institusi Pendidikan",
  government: "Instansi Pemerintah",
  organization: "Organisasi",
};

export function AffiliationPanel({
  account,
  isOrganization,
  initialReputation,
  initialAffiliates,
}: {
  account: Account;
  isOrganization: boolean;
  initialReputation: ReputationSummary | null;
  initialAffiliates: AffiliatesPageData | null;
}) {
  const router = useRouter();
  const [codeInput, setCodeInput] = useState("");
  const [lookupInfo, setLookupInfo] = useState("");
  const [busy, setBusy] = useState(false);
  const [message, setMessage] = useState("");
  const [error, setError] = useState("");
  const [affiliates, setAffiliates] = useState<AffiliatesPageData | null>(initialAffiliates);
  const [allowMemberUnlink, setAllowMemberUnlink] = useState<boolean>(
    initialAffiliates?.allow_member_unlink ?? account.allow_member_unlink ?? true,
  );
  const [copied, setCopied] = useState(false);

  async function copyCode(value: string) {
    try {
      await navigator.clipboard.writeText(value);
      setCopied(true);
      setTimeout(() => setCopied(false), 2000);
    } catch {
      setError("Gagal menyalin kode ke clipboard.");
    }
  }

  async function lookupCode() {
    setError("");
    setMessage("");
    setLookupInfo("");
    const code = codeInput.trim();
    if (!code) {
      setLookupInfo("Masukkan kode institusi atau corporate terlebih dahulu.");
      return;
    }
    setBusy(true);
    try {
      const response = await fetch(`/api/auth/institution-lookup?${new URLSearchParams({ code })}`);
      const json = (await response.json()) as { status?: boolean; message?: string; data?: { name?: string; organization_type?: string } };
      if (response.ok && json.status === true) {
        const typeText = orgTypeLabel[json.data?.organization_type || "organization"] || "Organisasi";
        setLookupInfo(`Ditemukan: ${json.data?.name} (${typeText})`);
      } else {
        setLookupInfo(json.message || "Kode tidak ditemukan.");
      }
    } catch {
      setLookupInfo("Gagal memeriksa kode.");
    } finally {
      setBusy(false);
    }
  }

  async function linkAccount() {
    setError("");
    setMessage("");
    const code = codeInput.trim();
    if (!code) {
      setError("Masukkan kode institusi atau corporate terlebih dahulu.");
      return;
    }
    setBusy(true);
    try {
      const response = await fetch("/api/affiliation", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ action: "link", institution_code: code }),
      });
      const json = (await response.json()) as { status?: boolean; message?: string };
      if (!response.ok || json.status !== true) {
        setError(json.message || "Gagal menautkan akun.");
        return;
      }
      setMessage(json.message || "Akun berhasil ditautkan.");
      setCodeInput("");
      setLookupInfo("");
      router.refresh();
    } catch {
      setError("Koneksi ke layanan afiliasi terputus.");
    } finally {
      setBusy(false);
    }
  }

  async function unlinkAccount() {
    setError("");
    setMessage("");
    setBusy(true);
    try {
      const response = await fetch("/api/affiliation", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ action: "unlink" }),
      });
      const json = (await response.json()) as { status?: boolean; message?: string };
      if (!response.ok || json.status !== true) {
        setError(json.message || "Gagal melepas tautan akun.");
        return;
      }
      setMessage(json.message || "Tautan akun berhasil dilepas.");
      router.refresh();
    } catch {
      setError("Koneksi ke layanan afiliasi terputus.");
    } finally {
      setBusy(false);
    }
  }

  async function reloadAffiliates(page = 1) {
    try {
      const response = await fetch(`/api/affiliation?page=${page}`);
      const json = (await response.json()) as { status?: boolean; data?: AffiliatesPageData };
      if (response.ok && json.status === true && json.data) {
        setAffiliates(json.data);
        setAllowMemberUnlink(json.data.allow_member_unlink);
      }
    } catch {
      // Keep current state on transient error
    }
  }

  async function toggleOrgPolicy(nextAllow: boolean) {
    setError("");
    setMessage("");
    setBusy(true);
    try {
      const response = await fetch("/api/affiliation", {
        method: "PUT",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ allow_member_unlink: nextAllow }),
      });
      const json = (await response.json()) as { status?: boolean; message?: string };
      if (!response.ok || json.status !== true) {
        setError(json.message || "Gagal memperbarui kebijakan organisasi.");
        return;
      }
      setAllowMemberUnlink(nextAllow);
      setMessage(json.message || "Kebijakan organisasi diperbarui.");
      await reloadAffiliates(affiliates?.pagination.current_page || 1);
      router.refresh();
    } catch {
      setError("Koneksi terputus.");
    } finally {
      setBusy(false);
    }
  }

  async function toggleMemberPolicy(memberId: string, nextAllow: boolean | null) {
    setError("");
    setMessage("");
    setBusy(true);
    try {
      const response = await fetch("/api/affiliation", {
        method: "PATCH",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ member_id: memberId, allow_self_unlink: nextAllow }),
      });
      const json = (await response.json()) as { status?: boolean; message?: string };
      if (!response.ok || json.status !== true) {
        setError(json.message || "Gagal mengubah kebijakan anggota.");
        return;
      }
      setMessage(json.message || "Kebijakan anggota diperbarui.");
      await reloadAffiliates(affiliates?.pagination.current_page || 1);
    } catch {
      setError("Koneksi terputus.");
    } finally {
      setBusy(false);
    }
  }

  async function removeMember(memberId: string, memberName: string) {
    setError("");
    setMessage("");
    setBusy(true);
    try {
      const response = await fetch(`/api/affiliation?${new URLSearchParams({ member_id: memberId })}`, {
        method: "DELETE",
      });
      const json = (await response.json()) as { status?: boolean; message?: string };
      if (!response.ok || json.status !== true) {
        setError(json.message || `Gagal melepas ${memberName}.`);
        return;
      }
      setMessage(json.message || `${memberName} berhasil dilepas dari organisasi.`);
      await reloadAffiliates(affiliates?.pagination.current_page || 1);
      router.refresh();
    } catch {
      setError("Koneksi terputus.");
    } finally {
      setBusy(false);
    }
  }

  if (isOrganization) {
    const orgCode = affiliates?.institution_code || account.institution_code || initialReputation?.institution_code || "-";
    const rep = initialReputation;
    const members = affiliates?.items || [];
    const pagination = affiliates?.pagination;

    return (
      <div className="dash-affiliation-stack">
        {error && <p className="dash-alert dash-alert-error" role="alert">{error}</p>}
        {message && <p className="dash-alert dash-alert-success" role="status">{message}</p>}

        <div className="dash-work-grid">
          <section className="dash-work-panel">
            <div className="dash-section-head">
              <div>
                <span>KODE ORGANISASI</span>
                <h2>Tautan Anggota & Reputasi</h2>
              </div>
            </div>
            <p className="dash-muted">
              Bagikan kode ini kepada karyawan, alumni, atau kreator terafiliasi agar ulasan proyek dan karya mereka otomatis terakumulasi ke reputasi {orgTypeLabel[rep?.organization_type || "organization"] || "organisasi"} Anda.
            </p>
            <div className="dash-code-box">
              <code>{orgCode}</code>
              <button type="button" className="dash-btn" onClick={() => copyCode(orgCode)} disabled={orgCode === "-"}>
                {copied ? "Tersalin" : "Salin Kode"}
              </button>
            </div>
            <div className="dash-policy-box">
              <div>
                <strong>Kebijakan Lepas Tautan Mandiri (Sub-Akun)</strong>
                <p className="dash-muted">
                  Akun yang mendaftar mandiri selalu bisa melepas tautan (resign). Pengaturan ini menentukan apakah akun yang dibuat langsung oleh organisasi Anda boleh melepas tautannya sendiri.
                </p>
              </div>
              <button
                type="button"
                className={allowMemberUnlink ? "dash-btn" : "dash-btn dash-btn-danger"}
                onClick={() => toggleOrgPolicy(!allowMemberUnlink)}
                disabled={busy}
              >
                {allowMemberUnlink ? "Diizinkan (Klik untuk Kunci)" : "Dikunci (Klik untuk Izinkan)"}
              </button>
            </div>
          </section>

          <aside className="dash-work-panel">
            <div className="dash-section-head">
              <div>
                <span>REPUTASI AGREGAT</span>
                <h2>Skor Anggota & Lulusan</h2>
              </div>
            </div>
            <div className="dash-workflow-list">
              <div><span>Rata-rata rating</span><strong>{rep ? rep.average_rating.toFixed(2) : "0.00"} / 5.00</strong></div>
              <div><span>Total ulasan anggota</span><strong>{rep?.total_reviews ?? 0}</strong></div>
              <div><span>Anggota terhubung</span><strong>{rep?.total_members ?? 0}</strong></div>
              <div><span>Anggota berulasan</span><strong>{rep?.rated_members_count ?? 0}</strong></div>
              <div><span>Proyek selesai</span><strong>{rep?.completed_projects_count ?? 0}</strong></div>
            </div>
          </aside>
        </div>

        <section className="dash-work-panel">
          <div className="dash-section-head">
            <div>
              <span>ANGGOTA TERAFILIASI</span>
              <h2>Daftar Member & Kontribusi Review</h2>
            </div>
          </div>

          {members.length === 0 ? (
            <p className="dash-empty">Belum ada anggota atau lulusan yang terhubung dengan kode organisasi Anda.</p>
          ) : (
            <>
              <div className="dash-table-wrap">
                <table className="dash-table">
                  <thead>
                    <tr>
                      <th>Nama</th>
                      <th>Tipe Akun</th>
                      <th>Review</th>
                      <th>Rating</th>
                      <th>Proyek</th>
                      <th>Aksi</th>
                    </tr>
                  </thead>
                  <tbody>
                    {members.map((member) => (
                      <tr key={member.id}>
                        <td>
                          <strong>{member.name}</strong>
                          <small className="dash-subtext">@{member.username}</small>
                        </td>
                        <td>
                          {member.is_sub_account ? (
                            <span className="dash-badge">Sub-Akun ({member.allow_self_unlink ? "Boleh Unlink" : "Terkunci"})</span>
                          ) : (
                            <span className="dash-badge dash-badge-soft">Tautan Kode (Mandiri)</span>
                          )}
                        </td>
                        <td>{member.total_reviews}</td>
                        <td>{member.average_rating.toFixed(2)}</td>
                        <td>{member.completed_projects}</td>
                        <td className="dash-actions-cell">
                          {member.is_sub_account && (
                            <button
                              type="button"
                              className="dash-btn dash-btn-sm"
                              disabled={busy}
                              onClick={() => toggleMemberPolicy(member.id, !member.allow_self_unlink)}
                            >
                              {member.allow_self_unlink ? "Kunci Unlink" : "Izinkan Unlink"}
                            </button>
                          )}
                          <button
                            type="button"
                            className="dash-btn dash-btn-danger dash-btn-sm"
                            disabled={busy}
                            onClick={() => removeMember(member.id, member.name)}
                          >
                            Lepas
                          </button>
                        </td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
              {pagination && pagination.last_page > 1 && (
                <div className="dash-pagination-row">
                  <button
                    type="button"
                    className="dash-btn dash-btn-sm"
                    disabled={busy || pagination.current_page <= 1}
                    onClick={() => reloadAffiliates(pagination.current_page - 1)}
                  >
                    Sebelumnya
                  </button>
                  <span>Halaman {pagination.current_page} dari {pagination.last_page}</span>
                  <button
                    type="button"
                    className="dash-btn dash-btn-sm"
                    disabled={busy || pagination.current_page >= pagination.last_page}
                    onClick={() => reloadAffiliates(pagination.current_page + 1)}
                  >
                    Berikutnya
                  </button>
                </div>
              )}
            </>
          )}
        </section>
      </div>
    );
  }

  const affiliated = account.affiliated_institution;
  const unlinkPolicy = account.affiliation_unlink_policy;

  return (
    <div className="dash-affiliation-stack">
      {error && <p className="dash-alert dash-alert-error" role="alert">{error}</p>}
      {message && <p className="dash-alert dash-alert-success" role="status">{message}</p>}

      <section className="dash-work-panel">
        <div className="dash-section-head">
          <div>
            <span>AFILIASI ORGANISASI</span>
            <h2>{affiliated ? "Akun Terhubung" : "Hubungkan Kode Institusi / Corporate"}</h2>
          </div>
        </div>

        {affiliated ? (
          <div className="dash-affiliated-card">
            <div>
              <strong>{affiliated.name}</strong>
              <p className="dash-muted">
                Kode: <code>{affiliated.institution_code || "-"}</code> · {orgTypeLabel[affiliated.organization_type || "organization"] || "Organisasi"}
              </p>
              <p className="dash-muted">
                {unlinkPolicy?.is_sub_account
                  ? "Status: Akun dibuat oleh organisasi."
                  : "Status: Tautan mandiri menggunakan kode organisasi."}
                {" "}Ulasan pekerjaan dan karya Anda ikut berkontribusi pada reputasi organisasi ini selama tautan aktif.
              </p>
            </div>
            {unlinkPolicy?.can_unlink ? (
              <button type="button" className="dash-btn dash-btn-danger" onClick={unlinkAccount} disabled={busy}>
                {busy ? "Memproses..." : "Lepas Tautan (Resign / Keluar)"}
              </button>
            ) : (
              <p className="dash-alert dash-alert-warn">
                {unlinkPolicy?.reason || "Pelepasan tautan mandiri dikunci oleh kebijakan organisasi."}
              </p>
            )}
          </div>
        ) : (
          <div className="dash-link-form">
            <p className="dash-muted">
              Masukkan kode resmi dari perusahaan (`CORP-...`), institusi pendidikan (`INST-...`), atau instansi (`GOV-...`) untuk menautkan akun Anda.
            </p>
            <div className="dash-link-row">
              <input
                type="text"
                value={codeInput}
                onChange={(e) => { setCodeInput(e.target.value); setLookupInfo(""); }}
                maxLength={24}
                placeholder="Contoh: CORP-XXXXXXX atau INST-XXXXXXX"
              />
              <button type="button" className="dash-btn" onClick={lookupCode} disabled={busy}>
                Cek Kode
              </button>
              <button type="button" className="dash-btn dash-btn-primary" onClick={linkAccount} disabled={busy}>
                {busy ? "Menautkan..." : "Tautkan Akun"}
              </button>
            </div>
            {lookupInfo && <p className="dash-muted" role="status">{lookupInfo}</p>}
          </div>
        )}
      </section>
    </div>
  );
}
