// Chỉ đọc: bản dựng trên TestFlight và nhóm người thử (chỉ đếm, không in tên hay email).
import { createPrivateKey, sign } from "node:crypto";
const b = (x) => Buffer.from(x).toString("base64url"), key = createPrivateKey(process.env.ASC_P8), now = Math.floor(Date.now() / 1000);
const h = b(JSON.stringify({ alg: "ES256", kid: process.env.ASC_KEY_ID.trim(), typ: "JWT" })), p = b(JSON.stringify({ iss: process.env.ASC_ISSUER_ID.trim(), iat: now - 10, exp: now + 600, aud: "appstoreconnect-v1" }));
const t = `${h}.${p}.${b(sign("sha256", Buffer.from(`${h}.${p}`), { key, dsaEncoding: "ieee-p1363" }))}`;
const g = async (u) => { const r = await fetch("https://api.appstoreconnect.apple.com" + u, { headers: { Authorization: `Bearer ${t}` } }), j = await r.json(); if (!r.ok) console.log(u.split("?")[0], r.status, j.errors?.[0]?.detail); return j; };
const app = (await g("/v1/apps?filter[bundleId]=vn.xuoidong.game")).data[0];
console.log("app:", app.attributes.name, app.attributes.primaryLocale, app.attributes.sku);
for (let i = 0; i < 12; i++) {
  const B = await g(`/v1/builds?filter[app]=${app.id}&include=buildBetaDetail&limit=5`), d = B.data?.[0];
  if (!d || d.attributes.processingState === "PROCESSING") { if (i < 11) { await new Promise((r) => setTimeout(r, 20000)); continue; } }
  for (const x of B.data || []) console.log("ban", x.attributes.version, x.attributes.processingState, "ma hoa:", x.attributes.usesNonExemptEncryption);
  if (!B.data?.length) console.log("chua thay ban nao");
  for (const x of B.included || []) console.log("noi bo:", x.attributes.internalBuildState, "| ben ngoai:", x.attributes.externalBuildState);
  break;
}
const G = await g(`/v1/betaGroups?filter[app]=${app.id}`);
for (const x of G.data || []) { const n = await g(`/v1/betaGroups/${x.id}/betaTesters?limit=50`); console.log("nhom:", x.attributes.name, x.attributes.isInternalGroup ? "noi bo" : "ben ngoai", "| tu nhan ban moi:", x.attributes.hasAccessToAllBuilds, "| so nguoi:", n.data?.length); }
if (!G.data?.length) console.log("chua co nhom nguoi thu");
