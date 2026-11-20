# ICA QA release status

Updated: 2026-11-20, Asia/Bangkok.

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

Next: verify the deployed browser flow fully after assets finish loading. Do not claim public/no-login access works until an administrator enables public access and it is verified. Do not reconnect the prototype to original ICA servers.
