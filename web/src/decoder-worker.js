import { decodePixels } from "./decoder-core.js";

self.onmessage = ({ data }) => {
  try {
    const value = decodePixels(new Uint8ClampedArray(data.buffer), data.width, data.height);
    self.postMessage({ value });
  } catch {
    self.postMessage({ value: null });
  }
};
