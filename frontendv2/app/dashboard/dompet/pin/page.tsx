import Link from "next/link";
import { redirect } from "next/navigation";
import { wallet } from "../server";
import { base } from "../model";
import { Setup } from "../forms";
import s from "../../booking/booking.module.css";

export const metadata = { title: "Buat PIN dompet" };
export default async function Page() {
  const { role, data } = await wallet(base + "/pin");
  if (data?.has_pin) redirect(base);
  return <div className={"dash-content " + s.scope}>
    <div className="dash-topline"><Link href={base}>← DOMPET</Link><span>{role.label}</span></div>
    <header className={s.head}><h1>Buat PIN dompet</h1></header>
    {data ? <Setup /> : <p role="alert">Status PIN belum bisa dimuat.</p>}
  </div>;
}
