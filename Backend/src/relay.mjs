import { createServer } from "node:http";
import { createHash, timingSafeEqual } from "node:crypto";
import { WebSocket, WebSocketServer } from "ws";
import { cleanPoint, isBand, simulate } from "./bands.mjs";

const version = 1;
const maximumBufferedBytes = 48_000;
const receiverTimeout = 25_000;

export function createRelay({ token, now = Date.now, interval = 400 } = {}) {
  const subscribers = new Map();
  const latest = new Map();
  const queue = new Set();
  const failed = new Set();
  const wss = new WebSocketServer({ noServer: true, maxPayload: 24_576 });
  let receiver;
  let active;
  let lastStatus = 0;

  const server = createServer((request, response) => {
    const path = request.url?.split("?", 1)[0];
    const valid = request.method === "GET" && ["/", "/health"].includes(path);
    response.writeHead(valid ? 200 : 404, {
      "Content-Type": "application/json; charset=utf-8",
      "Cache-Control": "no-store"
    });
    response.end(JSON.stringify(valid ? { service: "SignalHunter", version, receiver: Boolean(receiver) } : { error: "not_found" }));
  });

  const send = (socket, message) => {
    if (socket?.readyState === WebSocket.OPEN && socket.bufferedAmount < maximumBufferedBytes) {
      socket.send(JSON.stringify({ ...message, version }));
      return true;
    }
    return false;
  };

  const hasDemand = (band) => [...subscribers.values()].some((value) => value.source === "receiver" && value.band === band);

  function schedule() {
    if (!receiver || active) return;
    for (const band of queue) {
      queue.delete(band);
      if (hasDemand(band) && send(receiver, { type: "tune", band })) {
        active = { band, since: now() };
        return;
      }
    }
  }

  function queueBand(band) {
    if (active?.band !== band) queue.add(band);
    schedule();
  }

  function sendStatus(socket, band) {
    const message = latest.get(band);
    const recent = message && now() - message.timestamp < 5000;
    send(socket, {
      type: "status",
      source: "receiver",
      band,
      status: !receiver ? "receiver_offline" :
        failed.has(band) ? "sweep_failed" : recent ? "receiver_connected" : "awaiting_receiver"
    });
  }

  function subscribe(socket, message) {
    if (message.type !== "subscribe" || message.version !== version ||
      !isBand(message.band) || !["training", "receiver"].includes(message.source)) {
      socket.close(1008, "Invalid subscription");
      return;
    }
    const { band, source } = message;
    subscribers.set(socket, { source, band });
    if (source === "training") {
      send(socket, { type: "sweep", source, band, timestamp: now(), bins: simulate(band, now()) });
      return;
    }
    const previous = latest.get(band);
    if (receiver && previous && now() - previous.timestamp < 5000) send(socket, previous);
    else sendStatus(socket, band);
    queueBand(band);
  }

  function finishBand(message) {
    if (message.version !== version || !active || message.band !== active.band) return;
    if (message.type !== "sweep" && message.type !== "sweep_error") return;
    if (message.type === "sweep") {
      if (!validBins(message.bins)) return;
      const sweep = {
        type: "sweep", source: "receiver", band: active.band,
        timestamp: now(), bins: message.bins, point: cleanPoint(message.point)
      };
      failed.delete(active.band);
      latest.set(active.band, sweep);
      for (const [socket, state] of subscribers) {
        if (state.source === "receiver" && state.band === active.band) send(socket, sweep);
      }
    } else {
      failed.add(active.band);
      latest.delete(active.band);
    }
    if (hasDemand(active.band)) queue.add(active.band);
    active = undefined;
    schedule();
  }

  function pulse() {
    const time = now();
    const sendStatuses = time - lastStatus >= 1800;
    if (sendStatuses) lastStatus = time;
    if (receiver && active && time - active.since > receiverTimeout) receiver.terminate();
    for (const [socket, { band, source }] of subscribers) {
      if (source === "training") {
        send(socket, { type: "sweep", source, band, timestamp: time, bins: simulate(band, time) });
      } else if (sendStatuses) {
        sendStatus(socket, band);
      }
    }
    schedule();
  }

  function connect(socket, path) {
    socket.on("error", () => socket.terminate());
    if (path === "/receiver") {
      if (receiver) {
        socket.close(1013, "Receiver slot occupied");
        return;
      }
      receiver = socket;
      socket.on("close", () => {
        if (receiver !== socket) return;
        if (active && hasDemand(active.band)) queue.add(active.band);
        active = undefined;
        receiver = undefined;
        latest.clear();
        failed.clear();
      });
      socket.on("message", (bytes) => parse(socket, bytes, finishBand));
      send(socket, { type: "ready" });
      return schedule();
    }

    const deadline = setTimeout(() => {
      if (!subscribers.has(socket)) socket.close(1008, "Subscribe first");
    }, 12000);
    deadline.unref();
    let lastSubscription = 0;
    socket.on("message", (bytes) => {
      if (lastSubscription !== 0 && now() - lastSubscription < 500) {
        socket.close(1008, "Subscription rate limited");
        return;
      }
      lastSubscription = now();
      parse(socket, bytes, (message) => subscribe(socket, message));
    });
    socket.on("close", () => {
      clearTimeout(deadline);
      subscribers.delete(socket);
    });
  }

  server.on("upgrade", (request, socket, head) => {
    const path = request.url?.split("?", 1)[0];
    if (!["/live", "/receiver"].includes(path)) return reject(socket, "404 Not Found");
    if (path === "/receiver" && !authorized(request.headers.authorization, token)) return reject(socket, "401 Unauthorized");
    if (wss.clients.size >= 160) return reject(socket, "503 Service Unavailable");
    wss.handleUpgrade(request, socket, head, (connection) => connect(connection, path));
  });

  const timer = setInterval(pulse, interval);
  timer.unref();
  const heartbeat = setInterval(() => {
    for (const connection of wss.clients) {
      if (connection.awaitingPong) connection.terminate();
      else if (connection.readyState === WebSocket.OPEN) {
        connection.awaitingPong = true;
        connection.once("pong", () => { connection.awaitingPong = false; });
        connection.ping();
      }
    }
  }, 20_000);
  heartbeat.unref();

  function close() {
    clearInterval(timer);
    clearInterval(heartbeat);
    for (const connection of wss.clients) connection.close(1012, "Relay restarting");
    wss.close();
    return new Promise((resolve) => server.close(resolve));
  }

  return { server, close };
}

function authorized(header, token) {
  if (typeof token !== "string" || token.length < 24 || typeof header !== "string") return false;
  const expected = createHash("sha256").update(`Bearer ${token}`).digest();
  const actual = createHash("sha256").update(header).digest();
  return timingSafeEqual(expected, actual);
}

function reject(socket, status) {
  socket.end(`HTTP/1.1 ${status}\r\nConnection: close\r\nContent-Length: 0\r\n\r\n`);
}

function parse(socket, bytes, handler) {
  let message;
  try {
    message = JSON.parse(bytes);
  } catch {
    socket.close(1007, "Invalid JSON");
    return;
  }
  if (!message || typeof message !== "object" || Array.isArray(message)) {
    socket.close(1008, "Invalid message");
    return;
  }
  handler(message);
}

function validBins(values) {
  return Array.isArray(values) && values.length >= 3 && values.length <= 512 &&
    values.every((value) => Number.isFinite(value) && value >= -200 && value <= 100);
}
