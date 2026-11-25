# ICA QA release status

Updated: 2026-11-25, Asia/Bangkok.

## Revision 2 in progress

Owner resumed work on 25 November. All five existing collections remain. The prototype now opens directly into one wardrobe for forging, claiming and equipping. The guide is inline and opt-in; fishing rooms have labelled event entry and pearl guidance. Unrelated lobby, social and event modules are not booted. Original game behavior is guarded by PrototypeServer.

Latest completed source run after restart: 663 checks passed, zero failed, including every collection, portrait fitting, persistence, fresh guest entry before buying a weapon, firing, a boss catch earning pearls, reopening the wardrobe and recovery from stale inventory. The number of checks varies with the original random forge outcomes. Six backend tests passed again. Headless runs do not read or capture the owner's screen. Godot reports existing resource cleanup warnings at process exit; no in-flow script errors were observed in the completed run.

Revision 2 has not been deployed yet. The URL below still serves the 20 November build. Its platform access restriction remains unchanged. The focused web export is 195,084,566 bytes before HTTP compression, down 51.2% from 399,929,582 bytes. It keeps 328 media assets and omits 1,256 unrelated assets. The exported pack was checked in an empty project: all 328 required media remaps and the independent connection configuration are present; no test logs or deploy binding are included. See `tools/ica_skin_qa_server/README.md` for repeatable build and verification commands.

## Last deployed revision

- Separate checkout: ICA-Independent-Playtest, branch prototype/ica-skin-qa.
- Source checkpoint: 5eac494c.
- Deployed app: cwKFvwSYXDaG6MzNfaav9.
- Deployment: po7v1xw4xT4O6uGHefQYJ, completed successfully.
- Image digest: sha256:111847d9663b90f710907962d2764f835e3d3f54d8bb49c936eed9b049d5c7ea.
- Runtime log confirmed qa_ready on port 8080, independent backend, at 09:03:36 UTC.
- Game URL: https://ica-prototype-skin-20261120.zingplay.dev/.
- Named data volume attached at /data.
- Access remains zps. Public access request was rejected: Only admin can set mode to public. Owner requested public guest play; administrator action is still required.
- Native test: permanently owned inventory item 30050 now equips instead of entering trial. Room typeGunSkin and accepted ItemSet both become 30050. A skin forged through nine pieces, claimed and equipped through the UI, appears in the room with costume ninja.
- Room SkinOutfitIcon now appears below the quest icon and opens the existing costume catalog while retaining the room.
- Local browser tested automatic guest creation, CHEAT, purchase of Thần Kiếm and joining a room on the independent server.
- Backend tests: 4 passed, including two guest WebSocket clients, persistence, duplicate reward rejection and range serving.
- Trivy dependency and Dockerfile scans: zero HIGH/CRITICAL findings. Base image findings are confined to npm dependencies; Dockerfile removes npm/npx/yarn in the install layer.
- Native QA server process: 12824 on localhost:8789. This is only a local helper; deployed server runs independently.

Next: administrator enables public access, then verify a fresh visitor can play without VNG sign-in. The deployed game flow has already been verified. Do not reconnect the prototype to original ICA servers.

Live browser verification completed: the deployed URL automatically created guest 1, restored the 90,000 gold balance and bought base weapon after reopening, opened CHEAT, accepted purchase, and entered the fishing room through the normal island button. Fish and boss rendered, with SkinOutfitIcon visible beside the quest icon. App access still reports zps; public mode remains an administrator-only blocker.


Paused at owner request on 2026-11-20. Resume only when the owner asks. All functional changes are saved in this checkout; original source remains at E:/Prototye_ICA/ica_client_gd. Exported web files remain in tools/ica_skin_qa_server/public; local verification evidence and backups remain in ignored qa_logs. The deployed game runs independently of this computer. No further deployment or gameplay changes are pending tonight.
