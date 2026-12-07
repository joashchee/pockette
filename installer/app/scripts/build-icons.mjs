#!/usr/bin/env node
// Draws Pockette Installer's icon (the same shapes as public/favicon.svg) as a 1024 px PNG, with no dependencies:
// src-tauri/icons/source.png. `npm run icons` then makes the platform set with `tauri icon`. Original art, MIT with the app.
import { writeFileSync, mkdirSync } from "node:fs";
import { deflateSync } from "node:zlib";

const N = 1024, S = N / 64; // drawn on the SVG's 64-unit grid
const px = new Uint8Array(N * N * 4);
const hex = (h) => [parseInt(h.slice(1, 3), 16), parseInt(h.slice(3, 5), 16), parseInt(h.slice(5, 7), 16), 255];
const put = (x, y, c) => { const i = (y * N + x) * 4; px.set(c, i); };
function rect(x, y, w, h, color, r = 0) {
  const c = hex(color);
  for (let j = Math.floor(y * S); j < (y + h) * S; j++)
    for (let i = Math.floor(x * S); i < (x + w) * S; i++) {
      const u = i / S, v = j / S;
      const dx = Math.max(x + r - u, 0, u - (x + w - r)), dy = Math.max(y + r - v, 0, v - (y + h - r));
      if (r && dx * dx + dy * dy > r * r) continue;
      put(i, j, c);
    }
}
const circle = (cx, cy, r, color) => rect(cx - r, cy - r, 2 * r, 2 * r, color, r);

rect(10, 4, 44, 56, "#3b4252", 8);
rect(16, 10, 32, 24, "#88c0d0", 2);
rect(20, 15, 14, 3, "#2e3440"); rect(20, 21, 22, 3, "#2e3440"); rect(20, 27, 9, 3, "#2e3440");
rect(17, 42, 4, 12, "#d8dee9"); rect(13, 46, 12, 4, "#d8dee9");
circle(43, 44, 3, "#a3be8c"); circle(49, 50, 3, "#ebcb8b");
rect(38, 0, 12, 8, "#ebcb8b", 1);

// PNG: RGBA, filter 0 on every row
const raw = Buffer.alloc((N * 4 + 1) * N);
for (let y = 0; y < N; y++) Buffer.from(px.buffer, y * N * 4, N * 4).copy(raw, y * (N * 4 + 1) + 1);
const crcTable = Array.from({ length: 256 }, (_, n) => { let c = n; for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1; return c >>> 0; });
const crc = (b) => { let c = 0xffffffff; for (const x of b) c = crcTable[(c ^ x) & 255] ^ (c >>> 8); return (c ^ 0xffffffff) >>> 0; };
const chunk = (type, data) => {
  const len = Buffer.alloc(4); len.writeUInt32BE(data.length);
  const td = Buffer.concat([Buffer.from(type), data]);
  const c = Buffer.alloc(4); c.writeUInt32BE(crc(td));
  return Buffer.concat([len, td, c]);
};
const ihdr = Buffer.alloc(13); ihdr.writeUInt32BE(N, 0); ihdr.writeUInt32BE(N, 4); ihdr[8] = 8; ihdr[9] = 6;
const png = Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk("IHDR", ihdr), chunk("IDAT", deflateSync(raw)), chunk("IEND", Buffer.alloc(0))]);
mkdirSync(new URL("../src-tauri/icons/", import.meta.url), { recursive: true });
writeFileSync(new URL("../src-tauri/icons/source.png", import.meta.url), png);
console.log(`src-tauri/icons/source.png ${png.length} bytes`);
