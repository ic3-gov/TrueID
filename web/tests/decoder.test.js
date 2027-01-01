import test from "node:test";
import assert from "node:assert/strict";
import bwipjs from "bwip-js";
import { PNG } from "pngjs";
import { decodePixels } from "../src/decoder-core.js";

test("decodes a synthetic PDF417 image", async () => {
  const text = "TrueID PDF417 camera pipeline test";
  const png = PNG.sync.read(await bwipjs.toBuffer({ bcid: "pdf417", text, scale: 4, columns: 5, padding: 20 }));
  assert.equal(decodePixels(png.data, png.width, png.height), text);
});

test("decodes a rotated PDF417 image", async () => {
  const text = "TrueID rotation test";
  const png = PNG.sync.read(await bwipjs.toBuffer({ bcid: "pdf417", text, scale: 4, columns: 5, padding: 20 }));
  const pixels = new Uint8ClampedArray(png.data.length);
  for (let y = 0; y < png.height; y++) for (let x = 0; x < png.width; x++) {
    const from = (y * png.width + x) * 4;
    const to = (x * png.height + png.height - 1 - y) * 4;
    pixels.set(png.data.subarray(from, from + 4), to);
  }
  assert.equal(decodePixels(pixels,png.height,png.width),text);
});

test("decodes synthetic ANSI control separators and validates them", async () => {
  const sub = "DLDBB01012000\nDBA12312035\nDAJNJ\nDCGUSA\n\r";
  const text = "@\n\x1e\rANSI 000000100001DL0031" + String(sub.length).padStart(4, "0") + sub;
  const png = PNG.sync.read(await bwipjs.toBuffer({ bcid: "pdf417", text, scale: 4, columns: 6, padding: 20, backgroundcolor: "FFFFFF" }));
  const { evaluate } = await import("../src/validation.js");
  assert.equal(decodePixels(png.data, png.width, png.height), text);
  assert.equal(evaluate(text, 21, new Date(2026, 11, 31)).status, "eligible");
});
