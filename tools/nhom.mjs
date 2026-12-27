#!/usr/bin/env node
// Nhóm người thử nội bộ trên TestFlight: tạo nếu chưa có, thêm chủ tài khoản. Không in email, không gửi duyệt, không mời người ngoài.
import { createPrivateKey, sign } from "node:crypto";
const ID = "vn.muanoimua.game", b = (x) => Buffer.from(x).toString("base64url");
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
const app = (await api("GET", `/v1/apps?filter[bundleId]=${ID}&limit=5`)).data.find((x) => x.attributes.bundleId === ID);
if (!app) throw new Error("chưa có app");
console.log("app:", app.attributes.name, app.attributes.primaryLocale);
let ban;
for (let i = 0; i < 60; i++) {
  ban = (await api("GET", `/v1/builds?filter[app]=${app.id}&sort=-uploadedDate&limit=1&fields[builds]=version,processingState,usesNonExemptEncryption`)).data[0];
  if (ban && ban.attributes.processingState !== "PROCESSING") break;
  await new Promise((r) => setTimeout(r, 30000));
}
console.log("bản số", ban?.attributes.version, ban?.attributes.processingState);
let g = (await api("GET", `/v1/betaGroups?filter[app]=${app.id}&limit=20`)).data.find((x) => x.attributes.isInternalGroup);
if (!g) {
  g = (await api("POST", "/v1/betaGroups", { data: { type: "betaGroups", attributes: { name: "Nội bộ", isInternalGroup: true, hasAccessToAllBuilds: true }, relationships: { app: { data: { type: "apps", id: app.id } } } } })).data;
  console.log("đã tạo nhóm Nội bộ");
} else console.log("đã có nhóm", g.attributes.name);
const da = (await api("GET", `/v1/betaGroups/${g.id}/betaTesters?limit=50`)).data;
if (da.length) console.log("nhóm có sẵn", da.length, "người");
else {
  const u = (await api("GET", "/v1/users?filter[roles]=ACCOUNT_HOLDER&limit=5")).data[0];
  if (!u) throw new Error("không thấy chủ tài khoản");
  await api("POST", "/v1/betaTesters", { data: { type: "betaTesters", attributes: { email: u.attributes.username, firstName: u.attributes.firstName, lastName: u.attributes.lastName }, relationships: { betaGroups: { data: [{ type: "betaGroups", id: g.id }] } } } });
  console.log("đã thêm chủ tài khoản vào nhóm");
}
if (ban) { const d = await api("GET", `/v1/builds/${ban.id}/buildBetaDetail`); console.log("trạng thái nội bộ:", d.data.attributes.internalBuildState); }
