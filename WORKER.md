# Book of Scarab worker

`worker.js` is a Cloudflare Worker compatible with the app's `M0`–`M3`
protocol. It receives bootstrap data, token refreshes, telemetry and engagement
events, then selects web, wait or local-game mode.

## Runtime game configuration

Set `GAME_CONFIG_JSON` in `wrangler.toml` or as a Worker variable. Supported
fields are `goalScore`, `startTime`, `maxHits`, `bonusDuration`,
`speedRampInterval`, `speedRampFactor`, `baseFallSpeed`, `baseSpawnInterval`
and `dogDrift`. Values are bounded by the Worker and again by the app.

## Configuration

- `STATE_API_URL`: persistent device state endpoint.
- `FORKER_URL`: upstream decision/click endpoint.
- `ACCESS_TOKEN_ENABLE`: token passed to the upstream endpoint.
- `FIREBASE_PROJECT_ID`: Firebase project used for data pushes.
- `FIREBASE_ANDROID_PACKAGE_NAME`: `com.bookingger.scrabeus.chillyy`.
- `CFG_C`: enables diagnostic logs when set to `true`.

Secrets are installed with `wrangler secret put`, especially
`STATE_API_TOKEN` and `FIREBASE_SERVICE_ACCOUNT_JSON`.

Run `npx wrangler dev` for local development and `npx wrangler deploy` when
the variables and secrets have been configured.
