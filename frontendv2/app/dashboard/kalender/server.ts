import { accountGet } from "@/lib/auth-server";
import { knownStatus, type Detail, type Override } from "./calendar";

export function availabilityPath(id: string | number) {
  return "creators/" + encodeURIComponent(String(id)) + "/availability";
}

export async function loadDay(id: string | number, date: string) {
  const day = await accountGet<Detail>(availabilityPath(id) + "?date=" + date);
  if (!day || day.date !== date || !knownStatus(day.availability_status)) return null;
  return day;
}

export async function loadOverrides(id: string | number) {
  const records = await accountGet<(Override & { creator_id: string })[]>("profile/calendar");
  if (!Array.isArray(records)) return null;
  return records.filter(entry => String(entry.creator_id) === String(id));
}
