import { PDF417Reader, BinaryBitmap, HybridBinarizer, RGBLuminanceSource, DecodeHintType } from "@zxing/library";

export function decodePixels(rgba, width, height) {
  const luminance = new Uint8ClampedArray(width * height);
  for (let i = 0, p = 0; i < luminance.length; i++, p += 4) {
    const gray = (rgba[p] + 2 * rgba[p + 1] + rgba[p + 2]) >> 2;
    luminance[i] = Math.round((gray * rgba[p + 3] + 255 * (255 - rgba[p + 3])) / 255);
  }
  const hints = new Map([[DecodeHintType.TRY_HARDER, true]]);
  const reader = new PDF417Reader();
  function decode(data, w, h) {
    const source = new RGBLuminanceSource(data, w, h);
    return reader.decode(new BinaryBitmap(new HybridBinarizer(source)), hints).getText();
  }
  try {
    return decode(luminance, width, height);
  } catch {
    const rotated = new Uint8ClampedArray(luminance.length);
    for (let y = 0; y < height; y++) {
      for (let x = 0; x < width; x++) rotated[x * height + height - 1 - y] = luminance[y * width + x];
    }
    try {
      return decode(rotated, height, width);
    } catch {
      return null;
    }
  }
}
