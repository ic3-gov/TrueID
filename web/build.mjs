import { build } from "esbuild";
import { cp, mkdir, readFile, writeFile, readdir, rm } from "node:fs/promises";
import { join } from "node:path";
import { createHash } from "node:crypto";

await rm("dist", { recursive: true, force: true });
await cp("public", "dist", { recursive: true });
await build({
  entryPoints: { app: "src/app.js", "decoder-worker": "src/decoder-worker.js" },
  outdir: "dist",
  bundle: true,
  minify: true,
  format: "iife",
  target: ["safari16", "chrome100", "firefox100"],
  legalComments: "external"
});
await mkdir("dist/licenses", { recursive: true });
for (const dependency of ["@zxing/library", "@zxing/text-encoding", "ts-custom-error"]) {
  const path = join("node_modules", dependency);
  const files = await readdir(path).catch(() => []);
  for (const name of files.filter(x => /^(license|notice)(\.|$)/i.test(x))) {
    await cp(join(path, name), join("dist/licenses", dependency.replaceAll("/", "-") + "-" + name));
  }
}
await writeFile("dist/.nojekyll", "");
async function list(dir, prefix = "") {
  const all = [];
  for (const entry of await readdir(dir, { withFileTypes: true })) {
    const name = prefix + entry.name;
    if (entry.isDirectory()) all.push(...await list(join(dir, entry.name), name + "/"));
    else all.push(name);
  }
  return all;
}
const paths = (await list("dist")).filter(x => x !== ".nojekyll").sort();
const hash = createHash("sha256");
for (const path of paths) { hash.update(path); hash.update(await readFile(join("dist", path))); }
const cacheVersion = hash.digest("hex").slice(0, 16);
const cacheFiles = ["./", ...paths.map(x => "./" + x)];
await writeFile("dist/sw.js", `
const prefix = "trueid-" + self.registration.scope + "-";
const cacheName = prefix + ${JSON.stringify(cacheVersion)};
const files = ${JSON.stringify(cacheFiles)};
const urls = new Set(files.map(file => new URL(file, self.registration.scope).href));
self.addEventListener("install", event => {
  event.waitUntil(caches.open(cacheName).then(cache => cache.addAll(files)));
});
self.addEventListener("activate", event => {
  event.waitUntil(caches.keys().then(keys => Promise.all(keys.filter(key => key.startsWith(prefix) && key !== cacheName).map(key => caches.delete(key)))).then(() => self.clients.claim()));
});
self.addEventListener("fetch", event => {
  const request = event.request;
  if (request.method !== "GET" || !urls.has(request.url)) return;
  event.respondWith(caches.open(cacheName).then(async cache => {
    const hit = await cache.match(request);
    if (hit) return hit;
    const response = await fetch(request);
    if (response.ok) await cache.put(request, response.clone());
    return response;
  }));
});
`);
console.log("Built TrueID web app into dist; offline cache " + cacheVersion);
