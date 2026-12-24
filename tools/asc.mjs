#!/usr/bin/env node
// App Store Connect: đăng ký bundle ID nếu chưa có, và xem app đã được tạo chưa. Không bao giờ gửi duyệt.
import { createPrivateKey, sign } from "node:crypto";
import { appendFileSync } from "node:fs";
const ID = "vn.xuoidong.game", b = (x) => Buffer.from(x).toString("base64url");
function token() {
  const now = Math.floor(Date.now() / 1000), h = b(JSON.stringify({ alg: "ES256", kid: process.env.ASC_KEY_ID.trim(), typ: "JWT" }));
  const p = b(JSON.stringify({ iss: process.env.ASC_ISSUER_ID.trim(), iat: now, exp: now + 900, aud: "appstoreconnect-v1" }));
  return `${h}.${p}.${b(sign("sha256", Buffer.from(`${h}.${p}`), { key: createPrivateKey(process.env.ASC_P8), dsaEncoding: "ieee-p1363" }))}`;
}
async function api(m, path, body) {
  const r = await fetch("https://api.appstoreconnect.apple.com" + path, { method: m, headers: { Authorization: `Bearer ${token()}`, "Content-Type": "application/json" }, body: body && JSON.stringify(body) });
  const j = await r.json().catch(() => ({}));
  if (!r.ok) throw new Error(`${m} ${path.split("?")[0]} ${r.status} ${(j.errors || []).map((e) => e.detail || e.title).join("; ")}`);
  return j;
}
const l = await api("GET", `/v1/bundleIds?filter[identifier]=${ID}&limit=20`);
if (!l.data.some((x) => x.attributes.identifier === ID)) {
  await api("POST", "/v1/bundleIds", { data: { type: "bundleIds", attributes: { identifier: ID, name: "Xuoi Dong", platform: "IOS" } } });
  console.log("Đã đăng ký bundle ID", ID);
}
// Bật iCloud cho app để giữ tiến trình chơi giữa các máy
const bid = (await api("GET", `/v1/bundleIds?filter[identifier]=${ID}&limit=20`)).data.find((x) => x.attributes.identifier === ID);
const cap = (await api("GET", `/v1/bundleIds/${bid.id}/bundleIdCapabilities`)).data.map((x) => x.attributes.capabilityType);
if (!cap.includes("ICLOUD")) {
  await api("POST", "/v1/bundleIdCapabilities", { data: { type: "bundleIdCapabilities", attributes: { capabilityType: "ICLOUD", settings: [{ key: "ICLOUD_VERSION", options: [{ key: "XCODE_6" }] }] }, relationships: { bundleId: { data: { type: "bundleIds", id: bid.id } } } } });
  console.log("Đã bật iCloud cho bundle ID");
} else console.log("iCloud: đã bật");
const a = await api("GET", `/v1/apps?filter[bundleId]=${ID}&limit=5`), ok = a.data.some((x) => x.attributes.bundleId === ID);
console.log(ok ? "Đã có app trên App Store Connect" : `CHƯA CÓ APP: vào App Store Connect tạo app mới, chọn bundle ID ${ID}, rồi chạy lại`);
if (process.env.GITHUB_OUTPUT) appendFileSync(process.env.GITHUB_OUTPUT, `app=${ok ? "yes" : "no"}\n`);
