import Link from "next/link";
import { member } from "../server";
import { chat } from "../model";
import { Thread } from "../thread";
import s from "../../booking/booking.module.css";

export const metadata = { title: "Percakapan" };
export default async function Conversation({ params }: { params: Promise<{ id: string }> }) {
  const { id } = await params;
  const { room, owner } = await member(id);
  return <div className={"dash-content " + s.scope}>
    <div className="dash-topline"><Link href={chat}>← CHAT</Link><span>{room.isGroup ? "Grup" : "Pribadi"}</span></div>
    <header className={s.head}><h1>{room.name}</h1></header>
    <Thread key={owner + id} id={id} owner={owner} group={room.isGroup} />
  </div>;
}
