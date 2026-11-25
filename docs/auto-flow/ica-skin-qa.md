# Independent ICA skin QA

Current UI baseline was restored on 25 November. Use the original lobby, InventoryLayer, collection banners and card_demo screens. The one-page SkinTestHub was rejected and removed. Do not implement further work on that replacement.

Start `tools/ica_skin_qa_server/src/server.js` with Node 24 on localhost:8789. Use `config_env.qa.example.json` for the independent prototype. No ICA dev/live server is needed. Do not enable screen capture or simulator control without a new request from the owner.

1. Automatic guest login opens the original lobby.
2. CHEAT grants QA resources and the five base weapons, or purchases a base with QA gold. It uses no real payment.
3. Open the original outfit catalog from the lobby or the room's SkinOutfitIcon. The feature guide opens in the feature, not on login.
4. Select one of the five collection banners, then a variant. The original Nâng cấp action enters that collection's existing nine-piece board.
5. Choose an unopened piece and forge through the original confirmation and pearl/light animation. After nine pieces, claim the reward and use Trang bị on the original closeup. Animation and the equipped base weapon must match in the fishing room.
6. The room icon reopens the original catalog. Closing it retains the current room. Inventory equipment and saved puzzle progress remain in their original systems.

Run `tools/ica_skin_qa_server/verify-headless.ps1` for an isolated source run. The result must contain `ui: "classic"`. It checks every collection, a real forge effect and the original equipment button before entering the room. The backend uses fresh temporary SQLite data and the client a separate save; it does not overwrite normal native progress or read the screen.

`node --test tools/ica_skin_qa_server/test/qa.test.js` checks permanent purchases, persistence, invalid spends, identity, binary protocol, shared rooms, duplicate rewards, join reservations and asset serving. `test/web-boot.mjs` launches only a new isolated headless Chrome profile and must reach LobbyLayer without resource or script errors.

Future UX work must improve this existing system incrementally. See `docs/ICA-QA-STATUS.md` and `tools/ica_skin_qa_server/README.md` for the active release. The original source checkout on E: remains separate and unchanged.
