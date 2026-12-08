import { createRelay } from "../../src/relay.mjs";

const relay = createRelay({ token: process.env.SIGNALHUNTER_RECEIVER_TOKEN });
const port = process.env.PORT;
relay.server.listen(Number(port ?? 8787), port ? undefined : "127.0.0.1");

for (const signal of ["SIGTERM", "SIGINT"]) {
  process.once(signal, () => {
    const deadline = setTimeout(() => process.exit(0), 1500);
    deadline.unref();
    relay.close().then(() => process.exit(0));
  });
}
