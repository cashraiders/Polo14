import assert from "node:assert/strict";
import { once } from "node:events";
import { test } from "node:test";
import { WebSocket } from "ws";
import { createRelay } from "../src/relay.mjs";

const token = "ci-only-receiver-secret-fixture";

function nextMessage(socket, match) {
  return new Promise((resolve, reject) => {
    function onMessage(raw) {
      const frame = JSON.parse(raw);
      if (match(frame)) {
        cleanup();
        resolve(frame);
      }
    }
    function cleanup() {
      clearTimeout(timer);
      socket.off("message", onMessage);
    }
    const timer = setTimeout(() => {
      cleanup();
      reject(new Error("No matching relay response"));
    }, 4000);
    socket.on("message", onMessage);
  });
}

function subscribe(socket, source, band) {
  socket.send(JSON.stringify({ type: "subscribe", version: 1, source, band }));
}

test("streams labeled training, rejects unauthenticated receivers, and delivers hardware sweeps", async (context) => {
  const relay = createRelay({ token, interval: 80 });
  relay.server.listen(0, "127.0.0.1");
  await once(relay.server, "listening");
  const host = `127.0.0.1:${relay.server.address().port}`;
  const clients = [];
  context.after(async () => {
    for (const socket of clients) socket.terminate();
    await relay.close();
  });

  const open = (path, options) => {
    const socket = new WebSocket(`ws://${host}${path}`, options);
    clients.push(socket);
    return socket;
  };

  const health = await fetch(`http://${host}/health`);
  assert.deepEqual(await health.json(), { service: "SignalHunter", version: 1, receiver: false });
  const unauthorized = open("/receiver");
  const [failure] = await once(unauthorized, "error");
  assert.match(failure.message, /401/);

  const training = open("/live");
  await once(training, "open");
  const demo = nextMessage(training, (frame) => frame.type === "sweep");
  subscribe(training, "training", "weather");
  const sample = await demo;
  assert.equal(sample.source, "training");
  assert.equal(sample.band, "weather");
  assert.equal(sample.bins.length, 241);
  assert.ok(sample.bins.every(Number.isFinite));

  const first = open("/live");
  await once(first, "open");
  const offline = nextMessage(first, (frame) => frame.status === "receiver_offline");
  subscribe(first, "receiver", "aviation");
  await offline;

  const second = open("/live");
  await once(second, "open");
  const secondOffline = nextMessage(second, (frame) => frame.status === "receiver_offline");
  subscribe(second, "receiver", "broadcast");
  await secondOffline;

  const receiver = open("/receiver", { headers: { Authorization: `Bearer ${token}` } });
  const firstTune = await nextMessage(receiver, (frame) => frame.type === "tune");
  assert.equal(firstTune.band, "aviation");

  const observed = nextMessage(first, (frame) => frame.type === "sweep");
  const nextTune = nextMessage(receiver, (frame) => frame.type === "tune");
  const bins = [-88, -72, -90];
  const point = { latitude: 42, longitude: -71 };
  receiver.send(JSON.stringify({ version: 1, type: "sweep", band: "aviation", bins, point }));
  assert.equal((await nextTune).band, "broadcast");
  const measurement = await observed;
  assert.equal(measurement.source, "receiver");
  assert.deepEqual(measurement.bins, bins);
  assert.deepEqual(measurement.point, point);

  const invalid = open("/live");
  await once(invalid, "open");
  const closed = once(invalid, "close");
  subscribe(invalid, "receiver", "__proto__");
  assert.equal((await closed)[0], 1008);
});
