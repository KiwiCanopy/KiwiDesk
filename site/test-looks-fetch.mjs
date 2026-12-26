// Site CI runs this after npm ci. Locally: node site/test-looks-fetch.mjs.
import assert from "node:assert/strict";
import test from "node:test";
import sharp from "sharp";

const repo = "https://github.com/KiwiCanopy/KiwiDesk-Looks";
const row = {
  id: "mint",
  name: "Mint",
  author: "Alex",
  added: "2026-12-01",
  file: "looks/mint/look.json",
  image: { path: "looks/mint/screenshot.png" },
  like_url: repo + "/like",
  download_url: repo + "/download",
};
const index = (format = 1) => Response.json({ format, looks: [row] });

// Each import runs the build-time read once with fresh responses.
async function gallery(t, respond) {
  const waits = [];
  t.mock.method(globalThis, "setTimeout", (done, ms) => {
    waits.push(ms);
    queueMicrotask(done);
  });
  t.mock.method(console, "warn", () => {});
  const calls = {};
  const signals = new Set();
  t.mock.method(globalThis, "fetch", async (url, { signal }) => {
    const name = url.split("/").at(-1);
    calls[name] = (calls[name] ?? 0) + 1;
    signals.add(signal);
    return respond(name, calls[name]);
  });
  const { looks } = await import(`./src/lib/looks.ts?${t.name}`);
  const total = Object.values(calls).reduce((a, b) => a + b, 0);
  assert.equal(signals.size, total, "each attempt gets a fresh timeout");
  assert.equal(waits.length, total - Object.keys(calls).length);
  assert.ok(waits.every((ms) => ms >= 1000 && ms <= 5000));
  return { looks, calls };
}

test("index, look file and screenshot recover independently", async (t) => {
  const png = await sharp({
    create: { width: 2, height: 1, channels: 3, background: "green" },
  }).png().toBuffer();
  const { looks, calls } = await gallery(t, (name, attempt) => {
    if (name === "index.json") {
      if (attempt === 1) return new Response(null, { status: 503 });
      if (attempt === 2) throw new DOMException("timeout", "TimeoutError");
      return index();
    }
    if (name === "look.json") {
      if (attempt === 1) return new Response(null, { status: 429 });
      return Response.json({ look: { style: { "border.width": 7 } } });
    }
    if (attempt === 1) return new Response(null, { status: 502 });
    const headers = { "content-type": "image/png" };
    if (attempt === 2) {
      const stalled = new ReadableStream({
        start(controller) {
          controller.error(new DOMException("timeout", "TimeoutError"));
        },
      });
      return new Response(stalled, { headers });
    }
    return new Response(png, { headers });
  });
  assert.deepEqual(calls, {
    "index.json": 3, "look.json": 2, "screenshot.png": 3,
  });
  assert.equal(looks[0].sketch.ringWidth, 7);
  assert.equal(looks[0].image.width, 2);
});

test("a wrong image type drops only the screenshot immediately", async (t) => {
  const { looks, calls } = await gallery(t, (name) =>
    name === "index.json" ? index() : Response.json({}),
  );
  assert.equal(calls["screenshot.png"], 1);
  assert.equal(looks[0].image, null);
  assert.ok(looks[0].sketch);
});

for (const [name, response, attempts] of [
  ["persistent outage", () => new Response(null, { status: 503 }), 3],
  ["missing index", () => new Response(null, { status: 404 }), 1],
  ["invalid JSON", () => new Response("{"), 1],
  ["unknown format", () => index(99), 1],
]) {
  test(name, async (t) => {
    const { looks, calls } = await gallery(t, response);
    assert.deepEqual(calls, { "index.json": attempts });
    assert.deepEqual(looks, []);
  });
}
