# ICA independent skin playtest

Run with Node 24: `npm ci`, then `npm start`. The game and API share port 8789 locally, 8080 in the container. The backend uses no ICA dev or live endpoint.

Copy the exported Godot Web build to `public/`. Use `PrototypeServer: "auto"` in the client configuration. Web guest identity is an HttpOnly cookie; native identity is stored in the separate QA user directory. Guest IDs supplied by clients are not trusted.

The server persists the wallet, permanent base weapons and equipped base items in SQLite. Mount an app-specific named volume at `/data` before deploying. Collected chromatic skins and pearl puzzle progress use the existing client save, scoped to the QA application and guest profile. Clearing browser storage loses those local puzzle saves. QA economy and hit validation are simplified, as described in `docs/ica-skin-qa-gdd.md`.

CHEAT is intentionally available to every guest of this separate test application. There are no real-money payments. Additional production minigames and social services are outside this prototype backend.

Access requested by the owner is public guest play. On 2026-11-20 the platform rejected `--mode public` with `Only admin can set mode to "public"`. The app retains its existing VNG access gate until a platform administrator changes it. Do not bypass the gate through alternate routes.
