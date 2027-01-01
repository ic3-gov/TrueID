import { evaluate, formatDate } from "./validation.js";

const $ = id => document.getElementById(id);
const video = $("preview");
const canvas = document.createElement("canvas");
const ctx = canvas.getContext("2d", { willReadFrequently: true });
let stream = null;
let worker = null;
let timer = null;
let clearTimer = null;
let busy = false;
let generation = 0;
let torch = false;
let phase = "idle";

function readPreference(key, fallback) {
  try { return localStorage.getItem(key) ?? fallback; } catch { return fallback; }
}
function savePreference(key, value) {
  try { localStorage.setItem(key, String(value)); } catch {}
}
let minimumAge = Number(readPreference("trueid.minimumAge", "21"));
if (!Number.isInteger(minimumAge) || minimumAge < 18 || minimumAge > 25) minimumAge = 21;
let feedback = readPreference("trueid.feedback", "true") === "true";

function status(text) { $("scanStatus").textContent = text; }
function show(screen) {
  for (const id of ["scannerScreen", "resultScreen", "settingsScreen"]) $(id).hidden = id !== screen;
  $("settingsButton").hidden = screen === "settingsScreen";
}
function updateAge() { $("agePill").textContent = minimumAge + "+"; $("ageSelect").value = String(minimumAge); }
function clearResult() {
  clearTimeout(clearTimer);
  clearTimer = null;
  for (const id of ["resultTitle", "resultMark", "ageValue", "ageDescription", "resultDetail", "birthValue", "expiryValue", "regionValue"]) $(id).textContent = "";
  $("resultFields").hidden = true;
  $("resultAge").hidden = true;
}
function stopCamera() {
  generation++;
  clearInterval(timer);
  timer = null;
  if (worker) worker.terminate();
  worker = null;
  busy = false;
  if (stream) for (const track of stream.getTracks()) track.stop();
  stream = null;
  video.pause();
  video.srcObject = null;
  video.hidden = true;
  canvas.width = 0; canvas.height = 0;
  $("cameraPlaceholder").hidden = false;
  $("guide").hidden = true;
  $("cameraControls").hidden = true;
  $("torchButton").hidden = true;
  $("torchButton").textContent = "Light";
  $("torchButton").setAttribute("aria-pressed", "false");
  $("startButton").hidden = false;
  $("startButton").disabled = false;
  $("stopButton").hidden = true;
  $("photoButton").disabled = false;
  torch = false;
  phase = "idle";
}
function reset(message = "Your camera is off.") {
  stopCamera();
  clearResult();
  show("scannerScreen");
  status(message);
}
function displayResult(payload) {
  const result = evaluate(payload, minimumAge);
  stopCamera();
  clearResult();
  phase = "result";
  const titles = {eligible:"Age requirement met",underage:"Under minimum age",expired:"ID expired",review:"Manual review required"};
  const marks = {eligible:"✓",underage:"×",expired:"×",review:"!"};
  $("resultCard").className = "result " + result.status;
  $("resultTitle").textContent = titles[result.status];
  $("resultMark").textContent = marks[result.status];
  $("resultDetail").textContent = result.detail;
  if (result.data) {
    $("resultAge").hidden = false;
    $("ageValue").textContent = result.age;
    $("ageDescription").textContent = "years old · Required: " + minimumAge + "+";
    $("resultFields").hidden = false;
    $("birthValue").textContent = formatDate(result.data.birth);
    $("expiryValue").textContent = formatDate(result.data.expiration);
    $("regionValue").textContent = result.data.region;
  }
  show("resultScreen");
  if (feedback && "vibrate" in navigator) {
    navigator.vibrate(result.status === "eligible" ? 80 : [100, 60, 100]);
  }
  clearTimer = setTimeout(() => reset("Scan result cleared for privacy."), 60000);
}
function makeWorker(token, single = false) {
  worker = new Worker(new URL("./decoder-worker.js", document.baseURI));
  worker.onmessage = ({ data }) => {
    if (generation !== token) return;
    busy = false;
    if (typeof data.value === "string" && data.value.length) displayResult(data.value);
    else if (single) reset("No PDF417 barcode found. Try a sharper, well-lit image.");
  };
  worker.onerror = () => {
    if (generation === token) reset("The barcode reader failed to start. Reload and try again.");
  };
}
function sendFrame(source, width, height) {
  if (!worker || busy || width < 1 || height < 1) return;
  const scale = Math.min(1, 1600 / Math.max(width, height));
  const w = Math.round(width * scale), h = Math.round(height * scale);
  canvas.width = w; canvas.height = h;
  ctx.drawImage(source, 0, 0, w, h);
  const frame = ctx.getImageData(0, 0, w, h);
  ctx.clearRect(0, 0, w, h);
  busy = true;
  worker.postMessage({ buffer: frame.data.buffer, width: w, height: h }, [frame.data.buffer]);
}
async function startCamera() {
  reset();
  if (!window.isSecureContext || !navigator.mediaDevices?.getUserMedia) {
    status("Camera access requires HTTPS and a supported browser. Try Safari or scan an image instead.");
    return;
  }
  const token = generation;
  phase = "starting";
  $("startButton").disabled = true;
  $("photoButton").disabled = true;
  $("stopButton").hidden = false;
  status("Waiting for camera access…");
  try {
    const fresh = await navigator.mediaDevices.getUserMedia({
      audio: false,
      video: { facingMode: { ideal: "environment" }, width: { ideal: 1920 }, height: { ideal: 1080 } }
    });
    if (token !== generation || document.hidden) {
      for (const track of fresh.getTracks()) track.stop();
      return;
    }
    stream = fresh;
    video.srcObject = stream;
    video.hidden = false;
    $("cameraPlaceholder").hidden = true;
    await video.play();
    if (token !== generation) return;
    phase = "scanning";
    $("guide").hidden = false;
    $("cameraControls").hidden = false;
    $("startButton").hidden = true;
    $("stopButton").hidden = false;
    $("photoButton").disabled = false;
    const track = stream.getVideoTracks()[0];
    const capabilities = track.getCapabilities?.() ?? {};
    $("torchButton").hidden = !capabilities.torch;
    track.addEventListener("ended", () => {
      if (token === generation) reset("Camera disconnected. Start scanning again.");
    }, { once: true });
    makeWorker(token);
    status("Keep the barcode horizontal, well lit and fully in frame.");
    timer = setInterval(() => {
      if (generation !== token || phase !== "scanning" || document.hidden || video.readyState < 2) return;
      try { sendFrame(video, video.videoWidth, video.videoHeight); }
      catch { reset("Unable to read the camera preview. Try again."); }
    }, 450);
  } catch (error) {
    if (token !== generation) return;
    const messages = {
      NotAllowedError: "Camera permission was denied. Allow camera access in Safari settings and try again.",
      NotFoundError: "No camera was found. You can scan an image instead.",
      NotReadableError: "The camera is busy or unavailable. Close other camera apps and try again."
    };
    reset(messages[error.name] ?? "Unable to open the camera. Try Safari or scan an image.");
  }
}
async function scanPhoto(file) {
  if (!file) return;
  reset();
  const token = generation;
  phase = "photo";
  $("startButton").disabled = true;
  $("photoButton").disabled = true;
  $("stopButton").hidden = false;
  status("Reading the image on this device…");
  let image = null;
  let url = null;
  try {
    if (file.size > 30 * 1024 * 1024) throw Error("Choose an image smaller than 30 MB.");
    if ("createImageBitmap" in window) {
      try { image = await createImageBitmap(file); } catch {}
    }
    if (!image) {
      url = URL.createObjectURL(file);
      image = new Image();
      await new Promise((resolve, reject) => { image.onload = resolve; image.onerror = reject; image.src = url; });
    }
    if (token !== generation || document.hidden) return;
    makeWorker(token, true);
    sendFrame(image, image.naturalWidth || image.width, image.naturalHeight || image.height);
  } catch (error) {
    if (token === generation) reset(error instanceof Error ? error.message : "The image could not be opened.");
  } finally {
    image?.close?.();
    if (url) URL.revokeObjectURL(url);
  }
}
for (let age = 18; age <= 25; age++) {
  const option = document.createElement("option");
  option.value = String(age);
  option.textContent = age + "+";
  $("ageSelect").append(option);
}
updateAge();
$("feedbackToggle").checked = feedback;
$("ageSelect").addEventListener("change", event => {
  minimumAge = Number(event.target.value);
  savePreference("trueid.minimumAge", minimumAge);
  updateAge();
});
$("feedbackToggle").addEventListener("change", event => {
  feedback = event.target.checked;
  savePreference("trueid.feedback", feedback);
});
$("startButton").addEventListener("click", startCamera);
$("nextButton").addEventListener("click", startCamera);
$("stopButton").addEventListener("click", () => reset());
$("photoButton").addEventListener("click", () => { reset(); $("photoInput").click(); });
$("photoInput").addEventListener("change", event => {
  const file = event.target.files?.[0];
  event.target.value = "";
  scanPhoto(file);
});
$("settingsButton").addEventListener("click", () => { stopCamera(); clearResult(); show("settingsScreen"); phase = "settings"; });
$("doneButton").addEventListener("click", () => reset());
$("torchButton").addEventListener("click", async () => {
  const track = stream?.getVideoTracks()[0];
  if (!track) return;
  const token = generation;
  try {
    const enabled = !torch;
    await track.applyConstraints({ advanced: [{ torch: enabled }] });
    if (generation !== token) return;
    torch = enabled;
    $("torchButton").textContent = torch ? "Light on" : "Light";
    $("torchButton").setAttribute("aria-pressed", String(torch));
  } catch { status("Flashlight control is not supported on this browser."); }
});
document.addEventListener("visibilitychange", () => {
  if (document.hidden) reset("Scanner paused. Start scanning to continue.");
});
window.addEventListener("pagehide", () => reset());
const offline = $("offlineStatus");
offline.classList.add("unready");
if ("serviceWorker" in navigator && window.isSecureContext) {
  navigator.serviceWorker.register("./sw.js").then(() => navigator.serviceWorker.ready).then(() => {
    offline.textContent = "Offline access ready";
    offline.classList.remove("unready");
  }).catch(() => { offline.textContent = "Offline access unavailable. Keep an internet connection."; });
} else {
  offline.textContent = "Offline access unavailable in this browser.";
}
