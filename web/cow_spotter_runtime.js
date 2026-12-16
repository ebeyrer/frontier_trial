// Runs the Cow Spotter model in the browser with LiteRT.js (the web runtime
// for .tflite models). The Flutter web build calls window.cowSpotter.
//
// The model is an image classifier: one 224x224 picture in, six class scores
// out. On the phone, ML Kit proposes the object boxes. Here we score the whole
// photo, then slide a square window over it and keep the crops the model is
// sure show a cow. The model has no "background" class, so crops of sky or
// grass get a confident animal label too. That is why only cow crops count.

const LITERT_VERSION = '2.6.0';
const LITERT_CDN = `https://cdn.jsdelivr.net/npm/@litertjs/core@${LITERT_VERSION}`;
const MODEL_URL = 'assets/assets/model_unquant.tflite';
const LABELS = ['Squirrel', 'Cat', 'Horse', 'Cow', 'Sheep', 'Dog'];
const COW = LABELS.indexOf('Cow');
const INPUT = 224;

// Window sizes as a share of the photo's short side, and the overlap.
const WINDOW_SCALES = [1.0, 0.7, 0.5, 0.35];
const STRIDE = 0.5;
const MIN_CONFIDENCE = 0.6;
const MAX_DETECTIONS = 6;

let loading = null;

function load() {
  loading ??= (async () => {
    const litert = await import(`${LITERT_CDN}/+esm`);
    await litert.loadLiteRt(`${LITERT_CDN}/wasm/`);
    const model = await litert.loadAndCompile(MODEL_URL, {accelerator: 'wasm'});
    return {litert, model};
  })();
  loading.catch(() => { loading = null; });
  return loading;
}

async function score({litert, model}, source, sx, sy, sw, sh) {
  const canvas = new OffscreenCanvas(INPUT, INPUT);
  const ctx = canvas.getContext('2d', {willReadFrequently: true});
  ctx.drawImage(source, sx, sy, sw, sh, 0, 0, INPUT, INPUT);
  const rgba = ctx.getImageData(0, 0, INPUT, INPUT).data;
  // Teachable Machine models expect RGB scaled to [-1, 1].
  const input = new Float32Array(INPUT * INPUT * 3);
  for (let i = 0, j = 0; i < rgba.length; i += 4) {
    input[j++] = rgba[i] / 127.5 - 1;
    input[j++] = rgba[i + 1] / 127.5 - 1;
    input[j++] = rgba[i + 2] / 127.5 - 1;
  }
  const tensor = new litert.Tensor(input, [1, INPUT, INPUT, 3]);
  const outputs = await model.run(tensor);
  const scores = Array.from(outputs[0].toTypedArray());
  tensor.delete();
  outputs.forEach((t) => t.delete());
  return scores;
}

function best(scores) {
  let index = 0;
  for (let i = 1; i < scores.length; i++) if (scores[i] > scores[index]) index = i;
  return {index, confidence: scores[index]};
}

function overlap(a, b) {
  const x = Math.max(0, Math.min(a.x + a.w, b.x + b.w) - Math.max(a.x, b.x));
  const y = Math.max(0, Math.min(a.y + a.h, b.y + b.h) - Math.max(a.y, b.y));
  const inter = x * y;
  const smaller = Math.min(a.w * a.h, b.w * b.h);
  return {iou: inter / (a.w * a.h + b.w * b.h - inter), cover: inter / smaller};
}

// Window start positions along one side, always ending flush with the edge.
function starts(length, size, step) {
  const out = [];
  for (let p = 0; p + size < length; p += step) out.push(p);
  out.push(length - size);
  return out;
}

function windows(width, height) {
  const out = [];
  const short = Math.min(width, height);
  for (const scale of WINDOW_SCALES) {
    const size = short * scale;
    const step = size * STRIDE;
    for (const y of starts(height, size, step)) {
      for (const x of starts(width, size, step)) out.push({x, y, w: size, h: size});
    }
  }
  return out;
}

async function detect(bytes) {
  const runtime = await load();
  const bitmap = await createImageBitmap(new Blob([bytes]));
  const {width, height} = bitmap;
  const started = performance.now();

  // The whole photo first, squashed to a square like the training images.
  const scores = await score(runtime, bitmap, 0, 0, width, height);
  const candidates = [];
  for (const box of windows(width, height)) {
    const top = best(await score(runtime, bitmap, box.x, box.y, box.w, box.h));
    if (top.index === COW && top.confidence >= MIN_CONFIDENCE) {
      candidates.push({...box, ...top});
    }
  }
  bitmap.close();
  const crops = windows(width, height).length + 1;

  // Keep the most confident box in each cluster of overlapping boxes.
  candidates.sort((a, b) => b.confidence - a.confidence);
  const kept = [];
  for (const c of candidates) {
    const clash = kept.some((k) => {
      const o = overlap(k, c);
      return o.iou > 0.3 || o.cover > 0.6;
    });
    if (!clash) kept.push(c);
    if (kept.length === MAX_DETECTIONS) break;
  }

  return JSON.stringify({
    width,
    height,
    elapsedMs: performance.now() - started,
    runtime: 'LiteRT.js in your browser (WebAssembly)',
    crops,
    scores: Object.fromEntries(LABELS.map((label, i) => [label, scores[i]])),
    detections: kept.map((k) => ({
      label: LABELS[k.index],
      confidence: k.confidence,
      x: k.x, y: k.y, w: k.w, h: k.h,
    })),
  });
}

window.cowSpotter = {
  warmUp: () => load().then(() => undefined),
  detect: (bytes) => detect(bytes),
};
