import Link from "next/link";
import { redirect } from "next/navigation";
import { accountGet } from "@/lib/auth-server";
import { base, money, type Provider } from "../model";
import { wallet } from "../server";
import { Withdrawal } from "../forms";
import s from "../../booking/booking.module.css";

export const metadata = { title: "Tarik saldo" };
export default async function Page() {
  const { role, data } = await wallet(base + "/tarik");
  if (data?.pending) redirect(base + "?tab=requests");
  if (data && !data.has_pin) redirect(base + "/pin");
  const list = data ? await accountGet<Provider[]>("payment-providers") : null;
  const providers = Array.isArray(list) ? list.filter(p => p.type === "bank" || p.type === "ewallet")
    .map(({ id, name, type }) => ({ id, name, type })) : [];
  return <div className={"dash-content " + s.scope}>
    <div className="dash-topline"><Link href={base}>← DOMPET</Link><span>{role.label}</span></div>
    <header className={s.head}><div><h1>Tarik saldo</h1><p>Saldo dompet · {money(data?.balance)}</p></div></header>
    {data && providers.length ? <Withdrawal providers={providers} balance={Number(data.balance)} requestKey={crypto.randomUUID()} /> :
      <p role="alert">Dompet atau penyedia penarikan belum tersedia.</p>}
  </div>;
}
