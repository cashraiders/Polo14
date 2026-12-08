# SignalHunter WebSocket relay

The relay requires Node.js 24 or later. Search, journal, and permission-based Bluetooth measurements run on the iPhone. The relay streams labeled training data and optionally distributes measurements from one RTL-SDR station.

## Deploy and connect the iPhone build

Use a Netlify project that supports **Netlify Server**. Its runtime handles WebSocket upgrades and runs the entry at `netlify/server/index.mjs`. [Netlify Server setup](https://docs.netlify.com/build/server/get-started/)

Sign in to Netlify CLI 27.17 or later, create or link a project, and run the following from this folder.

```sh
npm ci
npm run deploy:ios
```

The command deploys the project, checks `/health` and a live training subscription, then writes the production WebSocket URL into `SignalHunter/RelayConfiguration.json` for the next app build. The app bundles that configuration automatically. There is no setup screen for the user.

For a Git-based deployment, set the base directory to `Backend`. If you upload through Netlify Drop while signed in, upload the full folder into a project with a build and Netlify Server enabled. After deploying through the dashboard, run `npm run deploy:ios -- https://YOUR-SITE.netlify.app` here to verify and bundle its existing endpoint. The privacy page is available at `/privacy.html`.

## Attach a receiver station

Run the station on a computer with an RTL2832U-based RTL-SDR dongle and a tuner that covers the selected bands, an antenna, and Osmocom `rtl_power` installed. Netlify hosts the relay. The station computer directly operates the USB receiver.

1. Generate a secret of at least 24 characters. Configure `SIGNALHUNTER_RECEIVER_TOKEN` in the Netlify project with the Functions scope, then redeploy. Never include the secret in an iOS build.
2. On the station computer, set `SIGNALHUNTER_RECEIVER_TOKEN` to the same secret and `SIGNALHUNTER_RELAY` to the site's `wss://` URL.
3. Run `npm ci` and `npm run receiver` in this folder. Keep the process running while surveying. The station reconnects automatically, and the relay requests sweeps as viewers select bands.
4. Optional station variables are `SIGNALHUNTER_RTL_DEVICE` for the device index or serial, `SIGNALHUNTER_RTL_GAIN` for fixed gain in dB, `SIGNALHUNTER_RTL_POWER` for a custom binary path, and `SIGNALHUNTER_LATITUDE` plus `SIGNALHUNTER_LONGITUDE` to publish the station position. Move or retune the station consistently for comparable measurements.

The WebSocket feed is public to viewers of the app. It streams only binned relative power and optional station coordinates. Keep the optional station coordinates unset for a private station location.

## Local verification

```sh
npm ci
npm test
npm start
```

The local server listens on 8787. In the Debug app scheme, set the Run environment variable `SIGNALHUNTER_RELAY_URL=ws://127.0.0.1:8787/live` for iPhone Simulator. The production build reads its packaged `wss://` endpoint. Training falls back to on-device sweeps when the relay is unreachable.
