import { createPrivateKey, createPublicKey, sign } from "node:crypto";
const b = (x) => Buffer.from(x).toString("base64url"), kid = process.env.ASC_KEY_ID.trim(), iss = process.env.ASC_ISSUER_ID.trim(), key = createPrivateKey(process.env.ASC_P8);
console.log("loai khoa p8:", key.asymmetricKeyType, key.asymmetricKeyDetails?.namedCurve);
console.log("Key ID trung Team ID:", kid === "Q3F37WBCVU" ? "CO, nham Team ID" : "khong");
const now = Math.floor(Date.now() / 1000);
for (const [n, c] of [["khoa nhom (Team Key)", { iss }], ["khoa ca nhan (Individual Key)", { sub: "user" }]]) {
  const h = b(JSON.stringify({ alg: "ES256", kid, typ: "JWT" })), p = b(JSON.stringify({ ...c, iat: now - 10, exp: now + 600, aud: "appstoreconnect-v1" }));
  const t = `${h}.${p}.${b(sign("sha256", Buffer.from(`${h}.${p}`), { key, dsaEncoding: "ieee-p1363" }))}`;
  const r = await fetch("https://api.appstoreconnect.apple.com/v1/apps?limit=1", { headers: { Authorization: `Bearer ${t}` } });
  console.log(n + ":", r.status);
}
