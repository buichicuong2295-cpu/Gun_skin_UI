# Independent ICA skin QA

Start `tools/ica_skin_qa_server/src/server.js` with Node 24, localhost:8789. Copy `config_env.qa.example.json` to ignored `config_env.json`. Start the game with simulator control on port 6537. This configuration routes game packets only to the independent server.

1. Guest session is created automatically; the lobby appears without an account ID field.
2. CHEAT opens a panel with gold, diamonds, pearls, base weapons, purchases and boss spawning. Buy a weapon for 10,000 QA gold or grant all base weapons. Resources are for the prototype only.
3. Enter a fishing room. `RoomScene.instance._skinPuzzleIcon` is named `SkinOutfitIcon`, below the quest icon in the left column. Call `onBtnClicked()` or press its TextureButton to open the existing costume catalog.
4. Acknowledge the first feature guide. Enter a collection, forge nine pieces, claim and equip a skin. The room remains behind the catalog. Close the catalog to continue shooting with the equipped animated skin.
5. In the inventory, click a permanently owned equipment cell. It must equip, rather than enter trial mode. Close the inventory; accepted equipment must appear in the current room and when rejoining.
6. Compare `ItemSet.getMine().getItemIds()`, `RoomModule.getInstance().equipments`, and `RoomScene.instance.myGun.typeGunSkin`. All must refer to the accepted base weapon. Its `gun.get_costume_skin()` must match the selected collected skin.
7. Join from another guest and confirm both seats appear. Shoot and catch a fish; gold is deducted and rewards are applied once. Restart the backend and reopen the same browser profile; wallet and bought base weapons must remain.

Backend verification: `node --test tools/ica_skin_qa_server/test/qa.test.js` covers permanent purchases, persistence, invalid spends, session identity, binary protocol, two guests in one room, duplicate hit rejection and byte-range asset serving.

The local QA screenshots and runtime logs are in ignored `qa_logs/`. The original checkout on E: is separate and unchanged.
