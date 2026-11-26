# ICA independent skin playtest

Run with Node 24: `npm ci`, then `npm start`. The game and API share port 8789 locally, 8080 in the container. The backend uses no ICA dev or live endpoint.

Use `PrototypeServer: "auto"` and `ServerConnect: "local"` in the client configuration. Web guest identity is an HttpOnly cookie; native identity is stored in the separate QA user directory. Guest IDs supplied by clients are not trusted.

The original game UI has been restored at the owner's request on 25 November. Keep the lobby, collection banners, variant banners, original forge screen, pearl/gold effects, reward reveal, equipment buttons and Spine animation. The replacement single-screen wardrobe was rejected and removed. Future simplification must use the existing UI. The server still preserves hidden owned data and supports all five collections.

On 26 November a contextual touch guide was added on top of that original UI. Open `http://127.0.0.1:8789/?skin-guide=1` to review it. The ordinary URL retains normal lobby entry. `node tools/ica_skin_qa_server/test/web-boot.mjs 'http://127.0.0.1:8789/?skin-guide=1'` also verifies the three-second preview advances to its first hint. See `docs/skin-touch-guide.md` for scope and persistence.

From the checkout root, run these steps in order:

1. `node --test tools/ica_skin_qa_server/test/qa.test.js`
2. `./tools/ica_skin_qa_server/verify-headless.ps1`. This creates a fresh temporary backend on localhost:8791 and a separate puzzle save. It does not open windows, capture the screen or overwrite the normal native guest cookie.
3. The headless result must contain `ui: "classic"`. This test exercises the original catalog, forge effect, claim, real equipment button and room for all five collections. Never use the rejected replacement UI as a verification target.
4. Save a source checkpoint, then `./tools/web_export/export.ps1 -DebugBuild` for a full build in `build/web/full`. Validate the resolved output directory is inside this checkout before rerunning an export. Godot needs write access to its cache in AppData. Do not reuse the old `skin-qa-v2` media profile; it excluded resources used by the restored lobby and catalog.
5. Run `tools/web_export/verify_pack.gd` from an empty temporary Godot project, with the pack and verbose runtime log as its two user arguments. This checks the exported media itself without falling back to source assets.
6. `node tools/ica_skin_qa_server/prepare-web.mjs`. Checks the export sizes, adds a unique asset release path, compresses and verifies files, and installs them into `public/`. The old web files are moved into ignored `qa_logs/web-backup-*`, not deleted.
7. With the localhost server running, `node tools/ica_skin_qa_server/test/web-release.mjs` checks the real HTTP files. `node tools/ica_skin_qa_server/test/web-boot.mjs` checks startup in a fresh headless Chrome profile inside ignored `qa_logs`. It does not connect to an existing browser, read a user's browsing data or capture images. It closes only the browser it starts.

Build and source verification do not publish anything. Deployment is a separate action against the already bound application. Do not create another app or change its access policy during a UI revision.

The server persists the wallet, permanent base weapons and equipped base items in SQLite. Mount an app-specific named volume at `/data` before deploying. Collected chromatic skins and pearl puzzle progress use the existing client save, scoped to the QA application and guest profile. Clearing browser storage loses those local puzzle saves. QA economy and hit validation are simplified, as described in `docs/ica-skin-qa-gdd.md`.

CHEAT is intentionally available to every guest of this separate test application. There are no real-money payments. Additional production minigames and social services are outside this prototype backend.

Access requested by the owner is public guest play. On 2026-11-20 the platform rejected `--mode public` with `Only admin can set mode to "public"`. The app retains its existing VNG access gate until a platform administrator changes it. Do not bypass the gate through alternate routes.
