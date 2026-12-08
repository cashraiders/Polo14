import { spawnSync } from "node:child_process";
import { writeFile } from "node:fs/promises";
import { WebSocket } from "ws";

const sourceDirectory = new URL("../", import.meta.url);
const destination = new URL("../../SignalHunter/RelayConfiguration.json", import.meta.url);

function deploy() {
  const result = spawnSync(
    "npx", ["--yes", "netlify-cli@latest", "deploy", "--prod", "--json"],
    { cwd: sourceDirectory, encoding: "utf8", stdio: ["inherit", "pipe", "inherit"] }
  );
  if (result.error) throw result.error;
  if (result.status !== 0) {
    if (result.stdout) process.stderr.write(result.stdout);
    throw new Error("Netlify deployment failed. Run netlify login and link or create a project first.");
  }
  const output = result.stdout.trim();
  const candidates = output.split(/\n(?=\{)/).reverse();
  for (const block of candidates) {
    try {
      const info = JSON.parse(block);
      const url = new URL(info.url ?? info.site_url ?? info.deploy_url);
      if (url.protocol === "https:") return url;
    } catch {}
  }
  throw new Error("Netlify did not return a production HTTPS URL. Pass the site URL explicitly.");
}

async function verify(url) {
  const healthURL = new URL("/health", url);
  healthURL.protocol = "https:";
  const health = await fetch(healthURL, { signal: AbortSignal.timeout(20_000) });
  if (!health.ok || (await health.json()).service !== "SignalHunter") throw new Error("SignalHunter health check failed.");
  const socket = new WebSocket(url, { handshakeTimeout: 15_000 });
  try {
    await new Promise((resolve, reject) => {
      const timer = setTimeout(() => reject(new Error("The WebSocket did not stream a sweep.")), 20_000);
      socket.once("error", (error) => { clearTimeout(timer); reject(error); });
      socket.once("open", () => socket.send(JSON.stringify({ type: "subscribe", version: 1, source: "training", band: "broadcast" })));
      socket.once("message", (data) => {
        clearTimeout(timer);
        try {
          const frame = JSON.parse(data);
          if (frame.type !== "sweep" || frame.version !== 1 || frame.source !== "training" ||
            !Array.isArray(frame.bins) || frame.bins.length < 3) throw new Error("Unexpected relay response.");
          resolve();
        } catch (error) { reject(error); }
      });
    });
  } finally {
    socket.terminate();
  }
}

async function main() {
  const input = process.argv[2];
  const origin = input ? new URL(input) : deploy();
  if (origin.protocol !== "https:" || origin.username || origin.password) throw new Error("Use the public HTTPS origin.");
  const stream = new URL("/live", origin);
  stream.protocol = "wss:";
  await verify(stream);
  await writeFile(destination, JSON.stringify({ webSocket: stream.href }, null, 2) + "\n");
  console.log(`Verified ${stream.href} and bundled it for the next iOS build.`);
}

main().catch((error) => {
  console.error(error.message);
  process.exitCode = 1;
});
