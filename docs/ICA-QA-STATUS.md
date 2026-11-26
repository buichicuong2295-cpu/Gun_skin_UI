# ICA QA release status

Updated 2026-11-26, Asia/Bangkok.

## Bold color blocks and black outlines

The owner supplied a stronger graphic reference while the grouped-collection export was finishing. The combined review now uses saturated green/blue/pink/gold/purple rarity blocks, dark ink borders, black bottom shadows and flat dark backgrounds. Collection slots and both family/variant banners share the existing catalog shader's new opt-in bold style. Primary skin names use white/gold text with black outlines; captions and secondary labels are quieter. No skin artwork, sizes, upgrade/equip callbacks or progression rules changed. The grouped 21-skin collection remains in the same update.

The final source run passed 3,761 checks, and all twelve backend checks passed. A previous verification run captured a 1008 rejected-request close during the known room-entry issue; `qa_logs/color-first-flow.log` preserves that evidence. Structured rejection diagnostics are enabled only for isolated verification via ICA_QA_DIAGNOSTICS, without changing rejection behavior or restarting the active preview backend. The next two full runs completed without failures, including the final source in 30 seconds. Web verification now also samples numeric pixels in its own isolated canvas to check the actual black outline and distinct green/blue slots, without reading the user's screen. Preparing the combined local web review; team deployment remains unchanged.

Installed combined local release `classic-restored-3a528a2cff8a-20261126090855`. Full export and all 533 referenced media passed validation; HTTP checks passed all eleven files, gzip and byte ranges. Isolated collection boot passed with 21 skins/five tiers, fourteen game packets, zero errors/failed requests and only localhost contacted. Rendered pixel checks passed: ink [6,8,15], common green [65,128,39], rare blue [33,141,201]. The same Codex tab was navigated to `?skin-collection=1` and loading completed. No new tab, screen capture, active backend restart or progress reset. Previous web build: `qa_logs/web-backup-20261126090855`. Team deployment remains unchanged.

## Grouped skin collection

The collection now shows all 21 skins in one scrollable page, grouped in ascending rarity from Common to Prestige. Each group has a rarity heading/icon and a three-column grid. Slots show only skin illustration and name, using the group's rarity color; unowned artwork is no longer greyed out. Removed repeated family/status text and ownership totals. The five lower rarity controls now jump to a group instead of hiding the other groups. Content builds only when first opened, with tutorial overlays and the floating CHEAT control hidden until leaving. Existing skin detail/equipment callbacks and ownership/progression remain unchanged. See `docs/skin-collection-layout.md`. Direct local preview: `?skin-collection=1`.

Verification passed 3,761 checks: all 21 entries, exact group membership and order, full-color artwork, correct rarity colors, uncut names/phone widths, real jump controls, original detail action and unchanged pearls, plus the existing forge/equip/room flows for all five collections. The first run encountered the previously observed room-entry timeout after the second collection; logs are retained as `qa_logs/collection-first-flow.log` and `qa_logs/collection-first-errors.log`. The verifier now uses real-time gameplay while in the room, keeping accelerated time for UI animations, and records WebSocket closure diagnostics if a failure recurs. A failed room entry now ends the test clearly instead of cascading into nil accesses. The fresh complete run passed in 29 seconds; no production network behavior was changed. Preparing the local web review update; team deployment remains unchanged.

## Larger banner upgrade actions

Removed the visible inline “Xem chi tiết” label from owned skin banners; the full banner retains its detail action and accessible action name. Enlarged each variant's Nâng cấp button from 154×52 to 185×63 and font 23 to 28, approximately twenty percent. Moved it up six pixels to keep the lower margin and narrowed the neighboring requirement label so it remains inside the text area, before the character art. Button callbacks, ownership status and forge rules are unchanged. The existing verification passed 3,539 checks on all five collections. Preparing the local web review update; team deployment remains unchanged.

Installed local release `classic-restored-5e6a5cbb87d9-20261126081317`. The export contains all 533 referenced media; HTTP checks passed eleven files, gzip and byte ranges. Isolated final-screen boot passed with fourteen packets and zero errors/failed requests. The existing Codex tab was reloaded and loading completed. No new tab, screen capture, backend restart or progress reset. Prior web build: `qa_logs/web-backup-20261126081317`. Team deployment remains unchanged.

## Text-only title and individual skin milestones

Removed the shirt/armor and all banner/pearl/flower decorations from the title using the built-in image_gen editor. The transparent text-only PNG is used through a tightly framed AtlasTexture; no PNG manipulation script was used. Existing title sources remain available. The prestige progress bar now shows individual skin milestone buttons: three prerequisites plus prestige for four collections, four prerequisites plus prestige for Dragon. Received milestones show green/check, pending milestones show tier colors/lock, and eligible unclaimed prestige has a gold rim. Milestones open their corresponding skin without spending currency. Normal nine-piece progress returns when leaving prestige.

Verification passed 3,539 checks on all five collections and three phone sizes, including out-of-order claims, eligible versus received prestige, milestone navigation and unchanged original forge/equip/room flows. An initial isolated run timed out on room entry after the second collection; it produced no milestone/layout errors. Its logs are retained in `qa_logs/milestones-first-flow.log` and `qa_logs/milestones-first-errors.log`. The fresh isolated rerun completed in 29 seconds without failures; no production network changes were made. Preparing the local review export. Team deployment remains unchanged.

Installed local release `classic-restored-00f4a6b6ed19-20261126080059`. Full export succeeded, all 533 referenced media are present, and HTTP checks passed eleven files, gzip and byte ranges. Isolated final-screen web boot received fourteen game packets with zero errors/failed requests and only localhost traffic. Reloaded the same Codex tab and observed loading complete, without creating a tab, capturing the screen, restarting the backend or resetting progress. Previous build remains in `qa_logs/web-backup-20261126080059`. Team deployment remains unchanged.

## Four-word feature title trial

The owner requested a title about changing skin/outfits, containing “ngọc” and three to four words. Proposed NGỌC HÓA TRANG PHỤC, NGỌC TRAI BIẾN HÓA and NGỌC ĐỔI TRANG PHỤC. After allowing time for the optional preference reply, built the first as the stated trial. The new transparent logo retains the original gold/purple style and replaces the shared TITLE asset; the previous art remains available. See `docs/skin-title-art.md` for the built-in image_gen prompt and file. All 3,431 source checks pass with the new imported image and the enlarged art/color/button refinements.

Installed combined local release `classic-restored-0c91f4ef3863-20261126073548`. Full export succeeded; all 533 referenced media are present, all eleven HTTP files plus gzip/byte ranges pass. Isolated final-screen Chrome boot received fourteen game packets with zero errors/failed requests and only localhost traffic. Reloaded the owner's existing Codex tab into the final-screen preview and observed loading complete. No new tab, screen capture, backend restart or progress reset. Previous build: `qa_logs/web-backup-20261126073548`. Team deployment remains unchanged.

## Clear prestige unlock requirements

The final prestige screen has a separate reward preview above a large gold unlock condition and three prerequisite skin cards, or four for Dragon. Following the owner's next review, the requirement frame is dark purple with a gold rim. Cards now show only larger skin art, with green owned cards and purple missing cards; ownership text remains in accessible names and tooltips. Tapping opens the exact forge board without spending pearls. The final action uses native gold SHOP_BUY art, a 424×80 hit area, 30 px bold text and pressed/focus feedback. Normal forge styling is restored when switching back. The final screen hides the misleading nine fragment controls and pearl-price strip. The existing prestige claim/equipment actions remain intact. Source verification passed 3,431 checks, covering all five collections, three phone sizes, empty/partial/complete/claimed collection states and restoration of the normal board.

Previous review release `classic-restored-d8a4fbf78b7f-20261126070621` passed pack validation with 533 media, HTTP checks and isolated final-screen web boot without errors or failed requests. The owner stopped browser control with Escape before that tab could be reloaded. The same local review tab can open `?skin-seal=1&skin-final=1` without changing progress. The latest color/art/button refinement is installed with the title trial above; team deployment remains unchanged.

## Background and equipment action polish

The owner annotated the current Codex game tab to dim the forge backdrop and improve Equip/Unequip buttons using existing game art. Added a 40% dark-blue layer directly after the hall background, behind all UI and ignoring input. The detail-screen button now uses the existing gold texture for TRANG BỊ and blue texture for GỠ TRANG BỊ, a larger 380×78 hit area, bold uppercase text and a clear active status. No artwork generation or gameplay changes. The local styles are duplicated before changing state textures.

3,200 source checks passed. All five collections were equipped, unequipped and equipped again through the real styled action; collection/equipment in-room, forge, rewards, fish and resource flows remain verified. Installed local release `classic-restored-074bbc3685b5-20261126063956`. The exported pack contains all 530 referenced media with no missing files; HTTP checks passed all eleven files, gzip and byte ranges. The existing Codex game tab was reloaded and its loading progress finished, without opening another tab or capturing the screen. Backend and progress were retained; the previous web build is in `qa_logs/web-backup-20261126063956`. Team deployment remains unchanged.

## Review browser preference

The owner wants updates reloaded in the existing ICA tab in Codex's in-app browser at `http://127.0.0.1:8789/`. Find and reuse that tab, then reload after installing an update. Do not launch the URL with Start-Process or create another tab unless explicitly requested. The current tab was reloaded and its loading progress finished. Keep browser access limited to the requested game tab; do not scan the desktop.

## Thirty-percent stronger seal beams

Owner requested thicker energy lines from unlocked gems into the character. Only line widths changed: core 3 → 3.9 and glow 14 → 18.2 design pixels. Color, alpha, curve, particles and gameplay remain as before. Source checkpoint `ef1a8f6f`; installed local release `classic-restored-ef1a8f6f3e00-20261126054026`. Full web export completed; the pack has all 530 referenced media with no missing files. HTTP checks passed all eleven files, compression and byte ranges. The backend was left running and progress retained. Previous local web build is in `qa_logs/web-backup-20261126054026`. Team deployment remains unchanged.

## Fish traffic, inline forging and five-base inventory

The owner requested three follow-ups: fix fish swimming in piles; remove the second forge-info popup; show only Vịt Vàng, Thần Kiếm, Ca Sĩ Nhí, Thần Bài and Rồng Lửa in the wardrobe. All three are implemented for the independent prototype. Inventory scope reads the existing five-collection catalog and deduplicates Singer aliases; unrelated equipment tabs are hidden. No inventory/progress is deleted. Selecting a gem only selects; the main forge button spends once and plays pearls/gold light on the selected gem, without opening the old information popup. Legacy non-prototype forging remains available.

Traffic root cause was the same orbit 107 and same phase for every spawn. Native routes are now distributed with staggered spawn timing, a density cap, path-completion cleanup, one active boss and a pause-aware wave clock. See `docs/fish-traffic.md`, `docs/skin-seal-board.md` and `docs/test-wardrobe-scope.md`.

Verification: 3,185 source-flow checks passed, including actual five-card inventory, alias ownership, forge click/effects with no popup, varied native fish paths and fish positions advancing. Twelve backend tests passed; traffic simulation covered six seeds, 720 seconds and 606 fish, with at least four visible fish and no persistent pile beyond one second at the tested 35 px threshold. An additional shared-tank case ensures newly seeded fish reach existing players and are not duplicated for a newcomer. All five skin and item/boss resource flows still pass. No screen capture was used. Team deployment remains unchanged.

Installed local release `classic-restored-cc06f9cc95e4-20261126045258`; frontend checkpoint `abbe8540`, backend update `cc06f9cc`. Exported pack contains all 530 runtime media references with no missing files. HTTP checks passed all eleven files, gzip and byte ranges, and active health confirms `fishTraffic: native-paths-v2`. The previous preview process was verified by listening PID, start time and served manifest before restart; QA data was backed up in `qa_logs/backend-backup-20261126_115348`. The previous web build remains in `qa_logs/web-backup-20261126045258`. Final isolated Chrome boot passed with fourteen game packets, zero errors/failed requests, only localhost traffic and correct rendered colors for all nine gems. Normal preview: http://127.0.0.1:8789/. All progress remains on the existing local profile/database.

## Rendered colors and complete playtest resources

Further owner feedback showed that all nine gems were still green. The earlier source/boot checks did not verify pixels. A new check on the exported game in isolated headless Chrome reproduced the error: the purple and gold slots were green-dominant. Both seal shaders multiplied texture color twice. They now pass vertex tint separately and write the texture result once. The web check now samples small RGB regions inside each of the nine gemstones without taking screenshots or reading the user's desktop/browser.

The owner also requested the missing in-room shop and a complete way to prepare resources for boss/skin testing. The independent backend now serves the four original quick-shop items, persists test shells, validates purchases/consumption and sends skill start/end messages. CHEAT has a one-click preparation kit, refill supplies, summon boss and defeat an existing boss through the original reward flow. The forge sources screen links directly to test resources. No variant skins are granted by the kit. See `docs/playtest-resources.md` for amounts, conditions and QA-only prices.

Eight backend tests and 2,011 source-flow checks passed, including actual quick-shop and kit buttons, support item use, boss-to-pearl reward and all five existing skin flows. Each source run now uses its own backend port and logs; an old process on port 8791 had been masking new backend behavior. It was left running and is no longer used by the verifier. Team deployment remains unchanged.

Installed local release `classic-restored-55ae5217036d-20261126042159`; frontend checkpoint `289b4840`, backend marker check `55ae5217`. Exported pack has all 528 media references with no missing files. All eleven HTTP files, byte ranges and gzip passed. Active `/healthz` confirms `playtestItems: 4`. The previous preview process on port 8789 was positively identified by PID, start time, command and served release before being stopped; the replacement was verified by its own ready log and listening PID. SQLite files were backed up in `qa_logs/backend-backup-20261126_112304` before the non-destructive shell-wallet migration. The old local web build is in `qa_logs/web-backup-20261126042159`.

Final exported-game color check passed all nine jewels: slots 1–3 green dominant, 4–6 purple, 7–9 gold. Headless Chrome reached the preview, received fourteen packets, with zero console errors or failed requests and only localhost contacted. Evidence is `qa_logs/restored-web-boot.json` and `qa_logs/restored-web-console.log`; only numeric color samples were read from the isolated test canvas, no screenshots. Normal review URL remains http://127.0.0.1:8789/ and direct seal preview http://127.0.0.1:8789/?skin-seal=1.

## Approved seal board trial

The owner chose mockup 3, "Phong ấn sức mạnh", and then requested removal of the small pink jewel ornament from every gem. The prototype forge board now uses one simplified round gemstone asset for all nine slots, recolored green/purple/gold; skin preview in the center; a clear selection, actual price/chance, progress and one forge action. The original collection screens, economy, save format, forge effects, reward, equipment and Spine remain. Question-mark help and contextual touch instructions remain. This is an explicitly approved board change, not the withdrawn whole-feature replacement.

Source verification passed 1,991 checks across five collections, including real forge clicks, miss/success, repeated taps, save reload, phone hit areas, prestige prerequisites, claim and equipment in the room. No screen capture was used. The smaller top ornament was removed through a transparent image edit, then the shared asset was reimported. See `docs/skin-seal-board.md` for art provenance and implementation boundaries. Local review route: http://127.0.0.1:8789/?skin-seal=1. The normal route remains the lobby. Team deployment stays unchanged.

Source checkpoint `5ba38416`; installed local release `classic-restored-5ba38416e271-20261126034502`. Full web export verified all 528 runtime media references and seal scripts/shaders in the exported pack, with zero missing files. HTTP checks passed all eleven files, compression and byte ranges. Isolated headless Chrome opened the seal preview, received twelve game packets, and reported zero console errors and failed requests. Only localhost was contacted; no screen capture. The previous local web build remains in `qa_logs/web-backup-20261126034502`. Persistent backend data was retained. Evidence: `qa_logs/ui-v2-flow.log`, `qa_logs/restored-web-boot.json`, `qa_logs/restored-web-console.log`, `build/web/full-export.log`.

## Touch guidance trial on the original UI

Owner approved trying contextual touch instructions. Source checkpoint `ffe84a35`; local web release `classic-restored-ffe84a359766-20261126024323`. Preview: http://127.0.0.1:8789/?skin-guide=1. This opt-in URL opens the existing feature and replays a three-second original-to-new skin illustration, then one hint and hand pointer at a time. Normal entry still opens the lobby. The poster under question mark remains, with a replay link beneath its existing button.

Only the new guidance layer, metadata and event hooks were added. The original layout, art, prices, chances, forge animations, reward reveal, equipment and Spine remain. Skip is remembered per profile in a separate guide settings file. Tutorial visuals and skipping do not grant skins or spend pearls. Lack of pearls, owned skins, reward claims and prestige goals receive contextual hints. See `docs/skin-touch-guide.md`.

Verification: 741 source checks passed, zero failed, including all five original collection flows, real claim/equip buttons, three phone sizes, text/image bounds, a clear tap target and phone-sized guide buttons. Six backend tests passed. The exported pack contains all 524 media assets used in the test and the new guide script. HTTP checks passed for all eleven files. Isolated headless Chrome reached the original lobby and preview, then automatically advanced from the three-second preview to the collection hint, with zero console errors or failed resource requests. Evidence is in ignored `qa_logs/restored-web-boot.json`, `qa_logs/restored-web-console.log` and `qa_logs/ui-v2-flow.log`. No screen was read or captured. Original Godot resource cleanup warnings remain at headless process exit.

This is a local review build, not a publication to the team URL. The local backend stays independent and its existing SQLite data was retained. The full pre-guide web build was backed up in `qa_logs/web-backup-20261126024323`.

## Original UI restored

The owner rejected the replacement single-screen wardrobe after seeing overlapping images and the loss of the system built together. It has been removed from source and local web serving. Do not bring it back. The previous 663-check run verified functionality but did not prove the visual layout was correct.

Restored from checkpoint `3b374c21`: original lobby, inventory, in-room outfit icon, five collection banners, variant list, forge screen, pearl flight, golden light effect, reward reveal, equipment UI, Spine and original room layout. Original source on E: remains separate and unchanged. No progress or inventory was reset. Hidden owned data is retained by the independent backend.

Source restoration checkpoint: `80e64ba8`. Two small nonvisual fixes remain: web login uses a prototype device string rather than unavailable OS.get_unique_id; the original Equip button resolves the base weapon for Duck and Trickster even though they use static collected art instead of a Spine skin mapping. Native automated tests use temporary saves and do not overwrite the normal guest cookie.

Restoration verification: 82 checks passed, zero failed. All five collections open the original catalog and board, forge through the original pearl/light effects, claim a skin, use the original Equip button, enter the original room with the matching weapon/costume, and reopen the original catalog from the room. Six backend tests passed. No screen was captured or read. Godot still reports cleanup warnings at exit; no in-flow script errors occurred in the passing run.

Local preview: http://127.0.0.1:8789. Its Node process is recorded in ignored `qa_logs/ui-v2-preview.pid`. Restart from `tools/ica_skin_qa_server` with Node 24, `HOST=127.0.0.1 PORT=8789`, command `node src/server.js`. Do not stop unrelated servers. Local preview stops when the computer shuts down.

The pre-rewrite web files are preserved in `qa_logs/web-backup-20261125055724`. The rejected web UI is preserved only for rollback evidence in ignored `qa_logs/web-rejected-20261125`; it must not be served. The full restored export in `build/web/full` is installed locally as release `classic-restored-80e64ba8b0e7-20261125095841`. All 516 media assets used during the classic source run are present in the actual exported pack. HTTP checks passed for all 11 files, gzip, raw byte ranges and versioned caching. Do not reuse the withdrawn skin-qa-v2 media profile or the earlier 51% reduction claim for this restored release.

Final restored web boot passed in an isolated headless Chrome profile: LobbyLayer reached, automatic guest session connected, 12 game packets received, zero failed resource requests and zero console errors. Only localhost was contacted by the application. Evidence is in ignored `qa_logs/restored-web-boot.json` and `qa_logs/restored-web-console.log`; no screenshots were taken. The browser test was closed; the local preview server remains running for the owner.

Next UX work must modify the existing UI: keep all five collections, hide unsupported outfits, improve guidance and event discovery, and reduce unrelated features gradually. Do not replace the visual system while simplifying its navigation. Review the restored baseline before applying that pass.

## Last deployed revision, unchanged

- App: `cwKFvwSYXDaG6MzNfaav9`, separate independent backend.
- URL: https://ica-prototype-skin-20261120.zingplay.dev/.
- Deployment: `po7v1xw4xT4O6uGHefQYJ` on 20 November.
- Image digest: `sha256:111847d9663b90f710907962d2764f835e3d3f54d8bb49c936eed9b049d5c7ea`.
- Named SQLite volume at `/data` preserves guest wallet and base inventory.
- Platform access is still zps/VNG. Setting public was rejected with “Only admin can set mode to public”. Do not bypass this gate.
- No revision made on 25 November has been deployed. The owner's team link was never replaced by the rejected UI.
