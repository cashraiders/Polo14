import { setTimeout as wait } from "node:timers/promises";
import { WebSocket } from "ws";
import { cleanPoint, isBand } from "../src/bands.mjs";
import { readSweep } from "../src/rtl-power.mjs";

function settings(environment) {
  const url = new URL(environment.SIGNALHUNTER_RELAY ?? "");
  if (url.protocol !== "wss:" && !(url.protocol === "ws:" && ["localhost", "127.0.0.1", "[::1]"].includes(url.hostname))) {
    throw new Error("SIGNALHUNTER_RELAY must use wss:// or a loopback development URL.");
  }
  url.pathname = "/receiver";
  url.search = "";
  url.hash = "";
  const token = environment.SIGNALHUNTER_RECEIVER_TOKEN;
  if (!token || token.length < 24) throw new Error("Set SIGNALHUNTER_RECEIVER_TOKEN to at least 24 characters.");
  const point = cleanPoint({
    latitude: Number(environment.SIGNALHUNTER_LATITUDE),
    longitude: Number(environment.SIGNALHUNTER_LONGITUDE)
  });
  return {
    url, token, point,
    device: environment.SIGNALHUNTER_RTL_DEVICE,
    program: environment.SIGNALHUNTER_RTL_POWER,
    gain: environment.SIGNALHUNTER_RTL_GAIN ? Number(environment.SIGNALHUNTER_RTL_GAIN) : undefined
  };
}

async function receiverSession(config, processSignal) {
  const socket = new WebSocket(config.url, {
    headers: { Authorization: `Bearer ${config.token}` },
    maxPayload: 24_576,
    handshakeTimeout: 12_000
  });
  const controller = new AbortController();
  const signal = AbortSignal.any([processSignal, controller.signal]);
  const shutdown = () => socket.terminate();
  processSignal.addEventListener("abort", shutdown, { once: true });
  let sweep;
  let reachedServer = false;

  const send = (payload) => {
    if (socket.readyState === WebSocket.OPEN) socket.send(JSON.stringify({ version: 1, ...payload }));
  };

  socket.on("message", (bytes) => {
    let message;
    try { message = JSON.parse(bytes); } catch { return; }
    if (message?.version !== 1) return;
    if (message.type === "ready") {
      reachedServer = true;
      console.log("Receiver relay connected.");
    }
    if (message.type !== "tune" || !isBand(message.band) || sweep || signal.aborted) return;
    const { band } = message;
    sweep = (async () => {
      try {
        const bins = await readSweep(band, { ...config, signal });
        sweep = undefined;
        send({ type: "sweep", band, bins, point: config.point });
      } catch (error) {
        if (!signal.aborted) {
          console.error(`Sweep failed for ${band}: ${error.message.split("\n")[0]}`);
          await wait(1500);
          sweep = undefined;
          send({ type: "sweep_error", band });
        }
      }
    })();
  });

  await new Promise((resolve) => {
    socket.on("error", (error) => {
      if (!signal.aborted) console.error(error.message);
    });
    socket.once("close", resolve);
  });
  controller.abort();
  await sweep;
  processSignal.removeEventListener("abort", shutdown);
  return reachedServer;
}

async function main() {
  const config = settings(process.env);
  const controller = new AbortController();
  for (const name of ["SIGINT", "SIGTERM"]) process.once(name, () => controller.abort());
  let delay = 1000;
  while (!controller.signal.aborted) {
    const connected = await receiverSession(config, controller.signal);
    if (connected) delay = 1000;
    await wait(delay, undefined, { signal: controller.signal }).catch(() => {});
    delay = Math.min(delay * 2, 16000);
  }
}

main().catch((error) => {
  console.error(error.message);
  process.exitCode = 1;
});
