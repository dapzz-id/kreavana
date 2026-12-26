export const base = "/dashboard/dompet";
export type Provider = { id: string; name: string; type: "bank" | "ewallet" };
export type Entry = {
  id: string; created_at: string; amount: string; fee: string; status: string;
  type?: string; description?: string; reference_number?: string; last_four?: string; provider?: string;
};
export type Wallet = {
  balance: string; has_pin: boolean; income: string; month: string; pending: Entry | null;
  history: { data: Entry[]; current_page: number; last_page: number };
};
export type Quote = { provider: string; fee: number; net: number };

export function money(value: unknown) {
  if (value == null || value === "" || !Number.isFinite(Number(value))) return "—";
  return new Intl.NumberFormat("id-ID", { style: "currency", currency: "IDR", maximumFractionDigits: 2,
    minimumFractionDigits: 0 }).format(Number(value));
}

export function amount(value: unknown) {
  return typeof value === "string" && /^[1-9]\d{4,12}$/.test(value) ? Number(value) : null;
}

export function validPin(value: unknown, setup = false) {
  return typeof value === "string" && (setup ? /^\d{6,8}$/ : /^\d{4,8}$/).test(value);
}

export function validAccount(value: unknown) {
  return typeof value === "string" && /^\d{6,30}$/.test(value);
}

const names = new Map(Object.entries({
  topup: "Isi saldo", transfer_send: "Transfer keluar", transfer_receive: "Transfer masuk",
  refund: "Pengembalian dana", escrow_refund: "Pengembalian escrow", withdrawal: "Penarikan",
  escrow_release: "Pendapatan proyek", payment: "Pembayaran", contract_payment: "Pembayaran kontrak",
  escrow_hold: "Dana ditahan", pending: "Menunggu diproses", completed: "Selesai",
  cancelled: "Dibatalkan", failed: "Gagal",
}));
export const label = (key: string) => names.get(key) ?? key.replaceAll("_", " ");
