# Independent ICA skin QA

Start `tools/ica_skin_qa_server/src/server.js` with Node 24, localhost:8789. Copy `config_env.qa.example.json` to ignored `config_env.json`. This configuration routes game packets only to the independent server. Do not enable screen capture or simulator control without a new request from the owner.

1. Guest session is created automatically. The focused wardrobe opens directly without the old lobby or account ID field.
2. Keep all five collections in `protocol/skin_test_catalog.json`. TEST opens QA gold, pearls, scoped base weapons and boss spawning. Hidden inventory stays in saved data.
3. Select a collection and variant, then forge nine pieces on the same page. Price, chance and the next action are visible. Claim and equip in one action; rejected equipment restores the accepted costume without losing the earned skin.
4. The question mark opens three illustrated steps inline. It never opens automatically. SĂN BOSS enters the fishing room. Both the labelled outfit icon and the pearl guidance banner reopen the same wardrobe over the current room and stop automatic fire. Closing returns to that room; leaving the room returns directly to the wardrobe.
5. In the inventory, click a permanently owned equipment cell. It must equip, rather than enter trial mode. Close the inventory; accepted equipment must appear in the current room and when rejoining.
6. Compare `ItemSet.getMine().getItemIds()`, `RoomModule.getInstance().equipments`, and `RoomScene.instance.myGun.typeGunSkin`. All must refer to the accepted base weapon. Its `gun.get_costume_skin()` must match the selected collected skin.
7. Join from another guest and confirm both seats appear. Shoot and catch a fish; gold is deducted and rewards are applied once. Restart the backend and reopen the same browser profile; wallet and bought base weapons must remain.

Backend verification: `node --test tools/ica_skin_qa_server/test/qa.test.js` covers permanent purchases, persistence, invalid spends, session identity, binary protocol, two guests in one room, duplicate hit rejection and byte-range asset serving.

The local QA screenshots and runtime logs are in ignored `qa_logs/`. The original checkout on E: is separate and unchanged.
