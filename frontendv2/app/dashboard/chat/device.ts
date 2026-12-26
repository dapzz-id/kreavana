import type { Device, Message } from "./model";

type Identity = { id: string; spki: string; privateKey: CryptoKey };
const encode = (bytes: ArrayBuffer) => btoa(String.fromCharCode(...new Uint8Array(bytes)));
const decode = (value: string) => Uint8Array.from(atob(value), c => c.charCodeAt(0));
// Match the existing Flutter encrypt package's RSA-OAEP envelope.
const rsa = { name: "RSA-OAEP", hash: "SHA-1" };

export async function createIdentity(): Promise<Identity> {
  const keys = await crypto.subtle.generateKey({ ...rsa, modulusLength: 2048,
    publicExponent: new Uint8Array([1, 0, 1]) }, false, ["encrypt", "decrypt"]);
  return { id: crypto.randomUUID(), privateKey: keys.privateKey,
    spki: encode(await crypto.subtle.exportKey("spki", keys.publicKey)) };
}

export async function identity(owner: string) {
  const db = await new Promise<IDBDatabase>((resolve, reject) => {
    const req = indexedDB.open("kreavana-chat", 1);
    req.onupgradeneeded = () => req.result.createObjectStore("devices");
    req.onsuccess = () => resolve(req.result);
    req.onerror = () => reject(req.error);
  });
  const load = () => new Promise<Identity | undefined>((resolve, reject) => {
    const req = db.transaction("devices").objectStore("devices").get(owner);
    req.onsuccess = () => resolve(req.result);
    req.onerror = () => reject(req.error);
  });
  try {
    const existing = await load();
    if (existing) return existing;
    const device = await createIdentity();
    await new Promise<void>((resolve, reject) => {
      const tx = db.transaction("devices", "readwrite");
      tx.objectStore("devices").add(device, owner);
      tx.oncomplete = () => resolve();
      tx.onabort = () => tx.error?.name === "ConstraintError" ? resolve() : reject(tx.error);
    });
    return await load();
  } finally { db.close(); }
}

export async function seal(text: string, devices: Device[]) {
  const raw = crypto.getRandomValues(new Uint8Array(48));
  const iv = raw.slice(0, 16);
  const key = await crypto.subtle.importKey("raw", raw.slice(16), "AES-GCM", false, ["encrypt"]);
  const ciphertext = encode(await crypto.subtle.encrypt({ name: "AES-GCM", iv }, key, new TextEncoder().encode(text)));
  const message_keys = await Promise.all(devices.map(async d => {
    const pub = await crypto.subtle.importKey("spki", decode(d.spki), rsa, false, ["encrypt"]);
    const wrapped = await crypto.subtle.encrypt({ name: rsa.name }, pub, raw);
    return { device_id: d.id, encrypted_key: encode(wrapped) };
  }));
  return { ciphertext, iv: encode(iv.buffer), message_keys };
}

export async function display(m: Message, device?: Identity) {
  if (!m.encryption_version) return m.text || (m.type === "audio" ? "Pesan suara" : "Lampiran");
  if (device && m.key && m.iv && m.ciphertext) {
    try {
      const raw = await crypto.subtle.decrypt({ name: rsa.name }, device.privateKey, decode(m.key));
      if (raw.byteLength !== 48 || encode(raw.slice(0, 16)) !== m.iv) throw new Error();
      const key = await crypto.subtle.importKey("raw", raw.slice(16), "AES-GCM", false, ["decrypt"]);
      const bytes = await crypto.subtle.decrypt({ name: "AES-GCM", iv: decode(m.iv) }, key, decode(m.ciphertext));
      return new TextDecoder().decode(bytes);
    } catch { /* No access to this message on this device. */ }
  }
  return "Pesan terenkripsi tidak dapat dibuka di perangkat ini.";
}
