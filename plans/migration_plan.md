# ICA — Port client_master (Cocos2d-html5) sang Godot 4

> Trạng thái: **Đang làm GĐ0** (cập nhật 2026-10-20)
> Ngày lập: 2026-10-20
> Nguồn: `D:\project\ica\client_master` (branch `master`, base commit `6b72009327`, 2026-10-09)
> Đích: `D:\project\ica\ica_gd` — Godot **4.7.2** (`D:\Godot_v4.7.2`)

---

## 0. Mục tiêu & phạm vi

| | Quyết định |
|---|---|
| Mục tiêu chính | Ra bản Godot **càng sớm càng tốt**, game **mượt hơn** bản Cocos |
| Nội dung | Giữ **nguyên 100%** như bản gốc (gameplay, số liệu, UI layout, text, flow) |
| Server | Giữ nguyên, **không đổi protocol** |
| Nền tảng | **Android + iOS** để release. **Web chỉ để test** (QA/dev, chưa có yêu cầu size/load) |
| Nhân sự | **1 người + Claude Code**, không có tech art. Claude Code làm phần lớn việc port, người review/test |
| Art | **Dùng asset hiện có** ở giai đoạn port. Improve art là giai đoạn riêng **sau khi gameplay ổn định**, dùng **AI image gen** |
| Server | Có server dev để kết nối từ GĐ0 |
| Bản Cocos | Vẫn tiếp tục ra update trong lúc port → cần cơ chế đồng bộ (mục 6) |

**Không nằm trong phạm vi**: đổi gameplay/balance, đổi UX flow, redesign UI, thêm tính năng mới.

---

## 1. Hiện trạng bản gốc

| Hạng mục | Quy mô | Vị trí |
|---|---|---|
| JS tổng | ~620k dòng / 2570 file | `src/` |
| — UI generated từ csd | 197k dòng (**không port tay**) | `src/game/_ccs/` |
| — Logic viết tay | ~420k dòng | `src/game/**`, `src/base`, `src/network`... |
| UI layout | 1287 `.csd` | `tools/ccs/**/cocosstudio/` |
| Spine | ~382 skeleton, **Spine 3.7.94** (vài file 3.8/4.x down-convert) | `res/texture/spine`, `res_*`, `tools/spine` |
| Sprite sheet | ~680 `.plist` + png | `res*/`, `tools/` |
| Shader | 17 GLSL | `res/shaders/` |
| Particle | plist particle, ~29 chỗ dùng | `res/texture/particle` |
| Font | ttf + bitmap `.fnt` | `res_*/fonts` |
| Network | TCP (native, `fr.GsnClient`) / WSS (web); binary packet + flatbuffers + protobuf; client guild riêng | `src/network`, `src/proto`, `src/protobuf` |
| Fish orbit | dữ liệu `.bin`/`.csv`, mô phỏng tất định theo server time | `tools/orbit`, `src/game/room/logic` |
| Localization | zp-locale → `res_*/localizeText/lang_*.json` | `tools/text-wrapper` |
| Market | 20 bộ `res_*` | `res_vn`, `res_th`, ... |
| Màn hình | Portrait, design 640×1136, FIXED_WIDTH/HEIGHT tuỳ tỉ lệ | `main.js`, `ClientConfig.js` |

**Kích thước module viết tay (dòng JS):**

| Module | Dòng | Ghi chú |
|---|---|---|
| event (01…35) | 55k | churn cao |
| mini-game | 44k | **churn cao nhất** (268 file đổi / 3 tháng) |
| room | 42k | core, khá ổn định |
| guild | 31k | |
| endless-boss | 30k | |
| shop | 16k | |
| card-collection | 14k | churn cao |
| system, profile, lobby, item, friend, inventory, vip, prophecy, medal-shop, map-saga, wheel, daily, streak, ranking, quest, mail, member-ship, ... | mỗi module 1–8k | |
| base, ui, utils, offer, popup, reward-item, libs | ~45k | framework |

**Tốc độ thay đổi** (3 tháng gần nhất, 300 commit): mini-game 268, _ccs 109, event 84, card-collection 68, room 23, item 14, protobuf 13. → Room/core ổn định, nên port trước. Event/mini-game nên port sau cùng.

Tài sản dùng lại từ dự án Bingo (`D:\project\bingo\client`), **đã copy vào `ica_gd/tools/`**:
- `tools/csd2tscn/` — converter `.csd` → `.tscn` + `plist2tres.py` (plist → `.tres`). Đã bỏ `resources/` và output mẫu của Bingo
- `tools/convertSpine/` — `spine_convert_3to4.py` (JSON 3.7/3.8 → 4.2) + `spine-godot-extension-4.2-4.6.1-stable.zip`
- `tools/scripts/check_case_paths.py` (bắt lỗi hoa/thường path khi build), `check_gdscript.sh` (lint, đã trỏ về ica_gd + Godot 4.7.2)
- Skill `cc2gd` + `references/api-mapping.md`, `patterns.md` — quy tắc convert, ScrollList, anchor/position
- `fix_tres_uid.py` nhắc trong báo cáo Bingo **không còn trong repo** → viết lại nếu cần

Bài học từ Bingo (`PORTING_REPORT.md`, ~17k dòng JS → 36 ngày):
- csd2tscn là tool quan trọng nhất, phải sửa nhiều vòng cho edge case (label align/skew, BMFont color, anchor (0,1), ScrollView). → Mở rộng tool **trước** khi convert hàng loạt
- Spine sau convert: một số animation phải tính lại position lúc runtime
- Headless export lỗi spine arm32 → chỉ export Android qua GUI. Cần xử lý trước khi tự động hoá build
- `PLIST_TEXTURE` trong Godot cần `STRETCH_KEEP` + giữ size atlas, nếu không icon bị co
- Khác Bingo: Bingo đổi protocol sang protobuf cả server. **ICA giữ nguyên protocol** → port codec binary/flatbuffers/protobuf hiện có

---

## 2. Kiến trúc Godot

### 2.1 Nguyên tắc
1. **Toạ độ logic giữ 640×1136.** Dùng `stretch_mode = canvas_items`, `aspect = expand`. Layout từ csd2tscn giữ nguyên toạ độ. Sau này thay texture độ phân giải cao hơn mà không phải sửa layout. (Đây là nền cho giai đoạn improve art.)
2. **Data-driven, không đổi logic.** Port 1-1 về hành vi. Chỉ đổi cách hiện thực ở những chỗ ảnh hưởng hiệu năng.
3. **Không dùng physics engine Godot cho gameplay.** Va chạm đạn–cá giữ circle body tự viết (`Physic.js`) để kết quả khớp server.
4. **Mọi text qua `Localization.text(key)`.** `HtmlTextBuilder` được port thành builder sinh BBCode cho `RichTextLabel`.
5. **Tuân thủ quy tắc skill `cc2gd`**: không sửa tay `.tscn` đã generate, script nằm trong `scripts/`, constant cho scene path, ScrollList cho mọi list...

### 2.2 Cấu trúc thư mục

```
ica_gd/
├── project.godot
├── addons/              # spine-godot, SDK plugin
├── assets/              # output của pipeline convert (KHÔNG sửa tay)
│   ├── common/          # từ res/
│   └── markets/<mk>/    # từ res_<mk>/ (override)
├── scenes/              # .tscn sinh từ csd2tscn (KHÔNG sửa tay)
├── scripts/
│   ├── core/            # autoload: Net, EventBus, SceneMgr, PopupMgr, ResMgr, Localization, Config, Time
│   ├── network/         # connector TCP/WS, packet codec, packet registry, guild client
│   ├── common/          # BaseNode, BaseScreen, ScrollList, RichTextBuilder, UIUtils, pool
│   ├── login/ lobby/ room/ shop/ ... # 1 folder / module JS
├── protocol/            # proto_schema.json, fbs_schema.json (sinh từ client_master/tools/protocol)
├── tools/               # pipeline convert (python), tham chiếu tới client_master
└── plans/
```

### 2.3 Những điểm làm game mượt hơn (không đổi nội dung)
- **Object pool** cho cá, đạn, lưới, coin fly, effect, popup item (bản gốc có `poolIngame.js`; mở rộng ra mọi thứ spawn liên tục).
- **Atlas + batching**: giữ sprite sheet, cá cùng loại dùng chung `SpriteFrames`. Hạn chế đổi material.
- **Preload** theo màn: vào room thì load bất đồng bộ toàn bộ fish/gun/effect của room đó (`ResourceLoader.load_threaded_request`).
- **Cập nhật orbit mỗi frame** theo server time (logic gốc), render ở refresh rate của máy (60/90/120Hz). Không lock 60.
- **Tách network khỏi render**: đọc socket hàng đợi trong `_process`, giới hạn thời gian xử lý packet mỗi frame.
- **Gom event UI** (coin, HUD) để update mỗi frame một lần thay vì mỗi packet.
- **Shader** viết lại bằng Godot shading language, dùng chung material instance.
- Đo trên máy Android cấu hình thấp + iPhone cũ. Có overlay FPS/frame time trong build dev.

### 2.4 Kết nối server (lấy từ bản JS hiện tại)
- Nguồn cấu hình: `res_<market>/config/json/server_config.json` → mảng `servers` theo id: `0 local`, `1 dev`, `2 sandbox`, `3 live`, `4 happy`. Godot **đọc lại chính file này** qua pipeline asset, không hardcode IP.
- Mỗi server có `balancers` (HTTP `?act=getServerInfo`, trả về `ip`, `port`, `quickplay`) và `addresses` dự phòng. Native dùng `balancers`/`addresses`, web dùng `balancersH5`/`addressesH5`. Logic: `src/game/loading/logic/ServerInfo.js`, kết nối: `src/network/NetworkConnector.js`.
- `local` không gọi balancer, dùng thẳng `addresses`.
- Máy dev hiện chọn **sandbox** (`client_master/config_env.json` → `"ServerConnect": "sandbox"`). Godot dùng cơ chế tương tự: file `config_env.json` bị gitignore, mặc định **dev/sandbox**, không bao giờ mặc định live.
- Guild dùng kết nối riêng (`GuildNetworkClient`), ip/port nhận qua packet.
- Login: cần xác nhận luồng lấy session (Zing portal/SDK) cho build dev. Kiểm tra trong GĐ0.

---

## 3. Pipeline chuyển asset (tự động, chạy lại được)

Mọi thứ sinh từ `client_master` bằng script trong `ica_gd/tools/pipeline/`; output **không commit** (gitignore), dựng lại bằng:

```
python tools/pipeline/run_all.py [--market vn]      # ~30s khi có cache, lần đầu vài phút
godot --headless --path . --import                   # Godot import file mới
```

| Nguồn (client_master) | Đích (ica_gd) | Tool | Trạng thái |
|---|---|---|---|
| `res/`, `res_<mk>/` (mirror) | `assets/common/`, `assets/markets/<mk>/` | `build_assets.py` | ✅ vn |
| sprite sheet `.plist` | atlas repack + `.tres` mỗi frame (`<dir>/frames/<sheet>/<frame>.tres`) | `plist2tres.py` (gọi từ build_assets) | ✅ 182 sheet / 7346 frame |
| `.png` thực chất là **gzip-ASTC** | PNG lossless từ `tools/texture-packer/**/export`, không có thì `astcenc -dl` | plist2tres / build_assets | ✅ 16/16 lossless |
| Spine 3.7 `.json` | `.spine-json` 4.2 + `.atlas` + `.png` | `spine_convert_3to4.py` | ✅ 380/380 load OK (`tests/pipeline/validate_spine.gd`) |
| Layout: **JSON đã publish** `res/content/**`, `res_<mk>/content/**` | `scenes/content/<x>.tscn` (`res.X = "content/<x>.json"` → `res://scenes/content/<x>.tscn`) | `build_ui.py` + csd2tscn | ✅ |
| Layout: `tools/ccs/ccs/export/**` (nguồn của `_ccs.*`) + ProjectNode chưa publish (csd) | `scenes/ccs/<rel>.tscn` | `build_ui.py` | ✅ tổng 1432/1432 load OK (`tests/pipeline/validate_scenes.gd`) |
| Frame animation cá | `SpriteFrames` | — | ⬜ GĐ2 (khi port Fish) |
| Particle `.plist` | `CPUParticles2D` | `particle2godot.py` (chưa viết) | ⬜ (đang copy nguyên plist) |
| `.fnt` / `.ttf` | FontFile | Godot import | ✅ import được; chưa so hình BMFont |
| `localizeText/lang_*.json` | Localization autoload | — | ⬜ (đang copy JSON) |
| Shader `.fsh` + `.material` | `.gdshader` | port tay | ⬜ (`.material` đổi đuôi `.material.cocos` để Godot không import) |
| `orbit*.bin`, config json | giữ nguyên, parser GDScript | `OrbitConfig` | ✅ orbit; config đọc trực tiếp |
| Protocol | `protocol/*.json` + `ProtoCmd/ProtoEnum/FbsEnum` | `gen_proto_schema.js`, `gen_fbs_schema.js` | ✅ |

**Vì sao layout lấy từ JSON chứ không từ csd:** so 605 JSON runtime với csd: 469 khớp, 48 khác (vd `LobbyScene`), 88 không có csd; trên 1114 cặp so được còn >700 ảnh và vài loại widget khác nhau. Runtime (`UIUtils.parseCCS` / `_ccs`) chỉ dùng JSON, nên JSON là bản đúng. Parser JSON dựng lại cây XML rồi dùng chung parser csd (chuẩn hoá: ctype gốc, kênh màu mặc định 255).

**Animation (csd2tscn/animation.py), theo đúng engine Cocos (`ActionTimeline.js`):** frame = 1/(60 × Speed) giây (trước đây sai: 30fps, không nhân speed vào key); **không autoplay** (Cocos chỉ chạy khi code gọi `play`); clip có tên từ `AnimationList` thành animation cùng tên; easing Sine/Quad/Cubic/Quart/Quint/Expo/Circ → `transitions`; CColor → `modulate:r/g/b`. Chưa hỗ trợ: Elastic/Back/Bounce easing (đang tuyến tính), TextureFrame (34 key), BlendFunc (55), FrameEvent (2), InnerAction (12).

---

## 4. Lộ trình

> Mô hình làm việc: **1 người + Claude Code**. Claude Code convert theo plan (skill `cc2gd --continue`), có thể chạy nhiều agent song song cho các module độc lập. Người review, chạy game, test với server dev.
>
> **Ước lượng thời gian**: chưa đưa con số cố định. Ở GĐ0–1 sẽ đo **tốc độ thực tế** (số dòng JS port + test xong / ngày). Sau đó tính lại toàn bộ lộ trình theo con số đo được. Phần tốn thời gian nhất là **test và sửa lệch** chứ không phải viết code.

### Giai đoạn 0 — Spike / POC (2–3 tuần) · **GATE**
- [x] Tạo project Godot 4.7.2, stretch 640×1136 _(export template Android/iOS/Web: chưa)_
- [x] Cài **spine-godot** `4.2-4.6.1`: chạy được trên Godot 4.7.2 (`tests/poc/spine_check`)
- [x] Chạy `spine_convert_3to4.py` cho 5 spine (Nemo, boss_arlong, dragon_golden, SailorMoon, VipDiamondAvatar), ảnh ở `tests/poc/`
- [x] Network: TCP handshake + login bằng user ID vào sandbox. Codec packet khớp byte với JS (`tests/parity/test_packet_codec.gd`). Protobuf: schema trích từ `protobuf_game.js` (`tools/pipeline/gen_proto_schema.js`, 413 message) + codec GDScript `Proto`, khớp protobufjs (`tests/parity/test_proto.gd`). _(WebSocket: chưa test)_
- [x] Room tối giản (`scenes/poc/poc_main.tscn`): join room/zone, đổi súng, nhận horde, cá bơi theo orbit, bắn, va chạm (Physic.js), FIRE protobuf, nhận reward. Sprite cá thật qua `plist2tres.py`, metadata va chạm qua `tools/pipeline/gen_fish_meta.js`
- [x] **Test tất định** orbit: sai số tối đa 0.00009px, 0.0019° (`tests/parity/test_orbit.gd`)
- [x] Chạy csd2tscn thử trên 25 csd của room + lobby (`RoomContent/cocosstudio/ui`, `lobby/cocosstudio`): 25/25 convert + load + render không lỗi, ảnh tổng hợp `tests/poc/csd_trial_contact.png`. Kết quả chi tiết ở "Ghi chú csd2tscn" bên dưới
- [ ] Đo FPS/frame time cùng 1 cảnh đông cá ở Cocos và Godot, trên Android + iOS
- [ ] Đo tốc độ port (dòng JS / ngày) để ước lượng lại lộ trình

**Ghi chú csd2tscn (2026-10-20):**
- Sprite sheet runtime nằm hết ở `res_<mk>/texture` (`res/texture` chỉ có spine/particle). Frame tra theo tên file trong plist runtime.
- 16 sheet trong `res_vn` là **ASTC nén gzip nhưng đuôi `.png`** (`tools/astc`). `plist2tres.py` đã thêm fallback: lấy PNG gốc lossless ở `tools/texture-packer/**/export` (plist phải trùng byte), nếu không có thì giải bằng `astcenc -dl`. Lần chạy này: 16/16 lấy được bản lossless.
- Đã sửa tool: map đường dẫn atlas `res/` → `assets/common/`, `res_<mk>/` → `assets/markets/<mk>/`; tên frame có thư mục con (`endless-boss-equip/x.png`).
- ~~Còn phải sửa~~ → đã xử lý trong `build_ui.py` (2026-10-20): font/ảnh lẻ tra theo tên file trong `assets/` (market trước, common sau) nên không cần chạy 2 lượt; ảnh csd tham chiếu không còn trong game vẫn để trống như Cocos. Market override hiện build theo 1 market một lần (`--market`).
- Widget chưa có mapping riêng (đếm trên toàn bộ csd): ListView 94, TextField 29, Particle 20, PageView 10, TextBMFont 2. Còn lại (ImageView, Text, Panel, Button, Node, Sprite, ProjectNode, Layer, ScrollView, LoadingBar, CheckBox) đã hỗ trợ.
- Chưa so sánh ảnh với bản Cocos (cần chụp màn hình Cocos tương ứng).
- Đã sửa (2026-10-20): con của Sprite2D/Node2D bị lệch +nửa kích thước cha (Cocos đặt con từ góc dưới-trái của cha, Godot lấy gốc ở anchor point) → converter + animation cộng `(-ax·w, -(1-ay)·h)` của cha. 36 layout đổi (pegasus, bingo, pickLuck, member-ship icon, tutorial...).

**Ghi chú layout màn dài (2026-10-20):** converter giờ tái hiện đúng `ccui.LayoutComponent.refreshLayout` (edge Left/Right/Both, percent, stretch; widget không có edge giữ khoảng cách tới **đáy**), root giữ kích thước thiết kế, `BaseNode` kéo layout ≥ 640×1136 ra full màn như `ccui.Helper.doLayout`. Kiểm bằng ảnh ở 640×1136 và 640×1386: HUD dính trên, nút dưới dính đáy, popup ở giữa. `mouse_filter` theo `TouchEnable` (bật → STOP, tắt → IGNORE) để chạm ra ngoài popup đóng được như Cocos. Còn lại: Sprite2D trong layout full màn vẫn tính từ đỉnh; animation Position dùng toạ độ thiết kế (lệch khi cha bị giãn).

**Ghi chú POC (2026-10-20):**
- Login dev = nhập user ID (`config_env.json` → `"UserId"`). Balancer sandbox trả trang HTML → dùng address dự phòng.
- Login lại cùng user ngay sau phiên trước: server không đẩy horde/echo một lúc (phòng cũ chưa giải phóng). User khác hoặc đợi vài phút thì bình thường → hành vi server, không phải lỗi client.
- Chưa port trong POC: freeze/extendedTime của wave, jackpot, vị trí súng thật (đang dùng placeholder, chờ csd room), hiệu ứng (lưới, coin fly), skin/spine cá, lion/piranha/điện, supermode, kiểm tra level súng (`gunByLevel`).
- Kích thước sprite dùng cho va chạm lấy từ frame mặc định (`fish_meta.json`); GĐ2 thay bằng port từng loại cá.
- `tools/scripts/check_gdscript.sh` báo lỗi giả "Identifier not found: Net" vì `--check-only` không nạp autoload.

**Tiêu chí qua gate**: Godot ≥ Cocos về FPS ở cảnh đông cá trên Android/iOS; spine 4.2 hiển thị đúng; login + bắn cá chạy với server dev; web build mở được để test.

### Giai đoạn 1 — Nền tảng & tooling (3–4 tuần)
- [~] Pipeline asset (mục 3): xong mirror/sheet/ASTC/spine/UI/protocol cho market vn, 1432 scene + 380 spine load OK. Particle (2026-10-20): plist Cocos chạy runtime bằng `CCParticleSystem` (port thuật toán cc.ParticleSystem, đọc plist bằng `PlistReader`, ảnh nhúng gzip+base64), 31/31 plist OK (`tests/scene/test_particles.gd`); export phải include `*.plist`. Còn: localization, shader, BMFont, 19 market còn lại, các loại keyframe còn thiếu
- [~] Core autoload (test `tests/scene/test_core_ui.gd`, ảnh `tests/scene/shot_popups.gd`):
  - [x] `EventBus` (cc.eventManager custom event + EventUtils.addListenerToNode, tự gỡ khi node rời tree), `CustomEvent` sinh từ CustomEvent.js
  - [x] `ScreenMgr` (ScreenMgr.js + MyLayer/GameLoop: registerScreen/viewScreenById, popup chết theo screen, pause/resume bù thời gian, Android back → ui_cancel)
  - [x] `Sound` (Sound.js: SFX pool + BGM, setting lưu `UserData`), `SoundEffects` sinh từ ResourceSound.js; `UserData` (fr.UserData)
  - [x] `ResMgr` (tra frame/file theo tên như cc.spriteFrameCache, index `frame_index.json`), `Res` (927 khoá `res.X` → đường dẫn Godot)
  - [x] Common UI: `BaseNode` (BaseNode+BaseScreen: syncAllChild, ui(name), button press fx, resize layout full màn), `ActionGame` (doZoomIn, showPopup/hidePopup/scaleOut của meow), `UIUtils` (đặt vị trí kiểu Cocos), `Utility` (style chữ)
  - [x] Popup: `PopupBehavior` (RootPopup/PopupBehavior), `PopupManager` (inform, showPopupInform, showPopupConfirm, showLayer...), `PopupInformWithEmo`, `PopupConfirmWithEmo`
  - [x] Server time (`SystemModule.getTimeServer/toClientTime/serverTime2ClientTime`, đã thử với sandbox)
  - [x] `CustomRichText` (RichText.js: markup <color/size/stroke/shadow/image> → BBCode, cả quirk gộp tag lồng nhau; Label tên `text_*` tự đổi như BaseNode/BaseScreen; test `tests/unit/test_rich_text.gd`), `ScrollList` (lấy từ Bingo)
  - [ ] ClientConfig, Net reconnect, guild connector (HtmlText xong 2026-10-20)
  - [x] Localization (`scripts/core/localization.gd`, test `tests/unit/test_localization.gd`); `LangsConfig` sinh từ ServerConfig.js (`gen_langs_config.js`), `GC.MARKET`/`marketPath` theo `resPath` (nhiều market dùng chung `res_gl`)
  - [x] Net: TCP + codec packet/protobuf/flatbuffers (GĐ0). Còn: reconnect, guild connector riêng, WebSocket test
- Chạy toàn bộ test: `bash tools/scripts/run_tests.sh` (thêm `--no-pipeline` để bỏ validate 1432 scene/380 spine)
- [x] Protobuf + FlatBuffers (không dùng addon, codec GDScript tự viết theo schema):
  - Nguồn: `client_master/tools/protocol` **tại commit mà client_master pin cho submodule** (đọc bằng `git show`, không đụng bản checkout). Bundle JS `protobuf_game.js` được phủ lên trên vì có lúc build từ commit protocol mới hơn pin (hiện +2 field, 0 xung đột).
  - `tools/pipeline/gen_proto_schema.js` → `protocol/proto_schema.json` (577 message), `ProtoCmd`, `ProtoEnum` (61 enum; enum trùng tên class Godot như `Theme` đổi thành `Theme_`). Codec `Proto`, test `tests/parity/test_proto.gd` (đối chiếu protobufjs).
  - `tools/pipeline/gen_fbs_schema.js` → `protocol/fbs_schema.json` (121 table), `FbsEnum`. Codec `FlatBuf` (decode + encode), test `tests/parity/test_flatbuf.gd` + `gen_fbs_golden.js --verify` (đối chiếu flatc 1.12 gốc cả hai chiều).
  - Lưu ý: nhánh `qc` của protocol đã đổi `IngameBroadcastInfo.gunId → roomType` và sửa ranking; khi client_master cập nhật pin thì chạy lại 2 script trên.
- [~] Common UI: xong BaseNode/BaseScreen, ScrollList, CustomRichText, HtmlText, UIUtils, ActionGame, TextUtils (fitTextWidth / adjustFontSizeWithArea) (xem mục Core). NotificationLayer (2026-10-21): `scripts/system/notification_layer.gd` + `notification_item.gd` (meow NotificationLayer/Item: thẻ rơi từ trên xuống, tối đa 3, nảy, pool 15; notifyBot giữa màn hình; notify / notifyWithOneSprite / ...AndRichText / addNotifyWithWidget / notifyWithOneAvatar / notifyJoinRoom / notifyLeaveRoom / bạn bè tặng quà-ném đồ / notifyItemCollected / notifyAchievementComplete / notifyQuestComplete / notifyPersonalRecordComplete / notifyPersonalRecord1stLogin), CanvasLayer 90 trên mọi màn hình; test `tests/scene/test_notification_layer.gd`. Còn: notifyStreakComplete, notifyMapSagaProgress, notifyEvent13/14/34, notifyMissionE26 (chờ các module đó)
- [~] Debug: `DebugOverlay` (F3: FPS, frame time avg/max, draw calls, node, RAM — chỉ debug build), packet log (`"PacketLog": true` trong config_env.json → user://packets.log, dạng `ms in|out id name hex`). Còn: cheat panel (`game/cheat`)
- [ ] Script build Android/iOS/Web (web = bản test)

**Chạy game (2026-10-20):** main scene = `scenes/main.tscn` (Main đăng ký handler + screen, mở LOGIN). Luồng đã chạy với sandbox: LoginScene → IDLoginLayer → requestAfterLogin → LobbyLayer (layout `_ccs.MenuLayer`, tên/ID/level/vàng) → Play → phòng (Room POC làm screen ROOM_NORMAL) → Esc/Back rời phòng → Lobby. Test tự động: `tests/scene/flow_login_lobby_room.gd`. Room POC chạy riêng: mở `scenes/poc/poc_main.tscn`.
- Layout `_ccs.*` không có JSON export trong repo → convert từ csd (`scenes/ccs/game/...`, hằng `Ccs.X`); ~118 class lệch nhẹ so với `src/game/_ccs/*.js` sinh tự động → kiểm khi port từng màn.
- Text có `UserData` localize/Empty/UpperCase (quy tắc ccs-parser) → converter đánh dấu, `BaseNode` dịch lúc nạp.
- Node preview của designer (FrameEvent chứa "Fake", tên chứa "fake", ảnh trong `/_fake/` — quy tắc tools/csdreader) bị converter bỏ, giống `_ccs` JS (vd `_fake` nền Halloween che nền lobby).

### Giai đoạn 2 — Core loop (6–8 tuần) · **Milestone M1: chơi được**
- [ ] Loading / update-asset / login / authen
- [~] Lobby, menu, chọn phòng, freemode, bot-freemode (bot-freemode xong 2026-10-21)
  - [x] Map saga (2026-10-20): `scripts/map_saga/` (MapSagaModule, MapSagaBase + 5 map, MapSagaUtils, MapSagaNetworkHandler 1047/1048/1049), `MapSagaButton` + `MapSagaQuestIcon`; LobbyLayer có carousel (kéo / chạm xoay, Play vào map đang chọn), nền + mascot spine + mark theo map (`_initBgr`, `updateBackground`). Join VIP/aquarium/dragon (`CmdSendJoinRoom` 1043), mọi ROOM_* screen tạm mở Room POC. CONSTANTS chuyển về LobbyModule (đọc đủ gói: TRIAL_MAP_ID, PEGASUS_*, ...). MemberShip tối thiểu (MEMBER_SHIP_INFO → isActive).
  - [x] MapSagaInfoPopup (2026-10-20): điều kiện mở (MapSagaQuestMilestone, mở nhanh bằng gem → 1048), cá của map (FishCell + FishConfigManager từ `fish_config.json`, lọc theo map), next/prev; ScrollList trong ScrollContainer cũ (SHOW_NEVER + SIZE_EXPAND_FILL). Hằng FishCellConfig sinh bằng `gen_fish_lib_constants.js`.
  - [x] HtmlText (2026-10-20): `scripts/common/html_text.gd` (RichTextLabel push API: font color/size/outline/shadow/style, img, br, strike); converter đánh dấu FrameEvent="HtmlText" → BaseNode thay. Lobby ID/Lv dùng markup như JS.
  - [x] MapSagaPopup (bản đồ tổng, hiệu ứng mở giấy lần đầu, ScrollList), MapSagaUnlockPopup (chuỗi popup sau MAP_SAGA_INFO), MapSagaLockPopup (2026-10-20). Test offline: `tests/scene/test_map_saga.gd`.
  - [x] (2026-10-21) Glow map dùng thử (EffectGlowRect.highlight3 + viền _glowOut4), Pegasus (PegasusBroadcast: tin chạy chữ 1 lần / lần xuất hiện, icon Pegasus trên nút map, getSuitableMap, xin lại CONSTANTS lúc xuất hiện kế; gọi từ phòng, MapSagaPopup, mini-game), thẻ thông báo tiến độ map (notifyMapSagaProgress, phòng gọi MapSagaModule.onFishCaught — trước đây thiếu), panel kỷ lục "King of the sea" trong MapSagaInfoPopup Long Cung (MapSagaPersonalRecordPanel), FishInfoLayer (`scripts/fish_lib/FishInfoLayer.gd`: ảnh / cá boss bơi bằng spine qua Fish.setUpForReview, mô tả, nút Bắt vào map phù hợp). gen_fish_visual.js + gen_fish_meta.js: thêm 3 Pegasus (Pegasus.getFishClass — trước đây cá Pegasus trong phòng không có hình, va chạm theo khung mặc định 100×100) và ghi spine.setSkin — 9 rồng Long Cung (53–61) + 3 Pegasus dùng chung atlas, trước đây hiện cùng một skin. Test: test_map_saga, test_notification_layer, test_fish_info_layer. CÒN: popup hội viên (MemberShipModule.showPopup chưa port).
  - [ ] Phần còn lại của menu: avatar, sự kiện, offer, nút dưới, red dot, HtmlText ID/Lv
  - Session "lobby" (2026-10-20, làm song song với room / event / mini-game; chỉ tạo folder module mới, chạm nhẹ main.gd / LobbyLayer.gd / login_manager.gd; test live dùng user 120: `tests/scene/live_lobby_features.gd`):
    - [x] Mail (`scripts/mail/`): MAIL_LIST / CLAIM / CLAIM_ALL / NEWS_INFO, MailPopup (MailSlot + HotNewsSlot), InboxContentLayer, ChangelogPopup (HtmlText), InboxRewardLayer tạm (session event sẽ nhận về scripts/reward/ với ItemCell); nút Hộp thư + red dot; PROFILE_USERINFO trong LobbyModule. Test `tests/scene/test_mail.gd`. CÒN: trả lời tin nhắn (friend), WebView, authorize Facebook, bay quà về nút lobby.
    - [x] Quest (`scripts/quest/`): QUEST_LIST / CLAIM / RENEW / WEEKLY / QUICK_FINISH, QuestLayer + QuestItemWidget + QuestGift (quà tuần), QuestUtils (mô tả / icon / đi tới phòng). Test `tests/scene/test_quest.gd`. CÒN: coupon offer trong phần thưởng, bonus VIP / trùng sinh, panel hội viên / VIP, TipUI, đi tới friend / wheel / mini-game / medal shop.
    - [~] Inventory (`scripts/inventory/`): InventoryLayer (tab dưới, title rơi, GuiCallOut tip), tab Vật phẩm (InventoryConsumableTabUI + thông tin HtmlText, tìm thêm / dùng thử), tab Ngoại trang (phòng thử đồ: súng = Gun/GunSkin của room, cánh = Wings, HUD, khiên, 3 ngọc, 7 ô gỡ, thử đồ, nút super mode), lưới InventoryTabUI (bố cục CKTableViewDelegate trên ScrollList), ItemSet + PROFILE_INVENTORY_EQUIP (gửi khi đóng). QuickInventoryPopup (phòng thử đồ trong phòng, gọi từ ghế; đồng ý → PROFILE_INVENTORY_EQUIP + RoomScene.equipments). Test `tests/scene/test_inventory.gd`, `test_quick_inventory.gd`. CÒN: tab Hồ cá (FishSkinTabUI), tab voucher, preview đạn (trail), khung buff, HUD spine, tự chọn super mode, item mới / red dot từng món, ItemsManager.sortSkins.
    - [x] Medal shop (`scripts/medal_shop/`): MEDAL_SHOP_INFO_NEW / BUY_ITEM, MedalShopData (hot deal, shopId→itemId), MedalShopUI (CurrencyFrame, TripleButtonTab, 3 tab hàng 3 ô), MedalShopItemUI (giá / khoá cấp / hồi / hot deal / số ngày, cánh vẽ bằng Wings), MedalShopBuyPopup (số lượng, giữ để tăng nhanh), MedalShopQuickBuyPopup trong phòng (giữ để mua liên tục, x1/xN super mode, icon bay về phòng qua hook). Test `tests/scene/test_medal_shop.gd`. Ô sò đầu tab vật phẩm (MedalShopClamSlot: chờ / đang mở đếm ngược / sẵn sàng + chấm đỏ, anim nảy / nhấp nhô, bảng thông tin quà) và anim mở sò (ClamOpenEffect, quà bay về khung tiền); test `tests/scene/test_clam.gd`. CÒN: hiệu ứng EffectTakeItemLayer, preview spine súng / cá, shop thanh toán (nút + vàng / KC).
    - [~] Daily (`scripts/daily/`): DailyModule + DailyModuleData (DAILY_REWARD_GET / MILESTONE_INFO / ONLINE_CLAIM / MILESTONE_CLAIM / CLAIM_CLAM / DAILY_SUPPORT_GOLD, khiên hỗ trợ phá sản, luồng hết vàng → PopupRuleManager); quà vàng online trong tab vật phẩm của shop (nhận, đếm ngược, xu bay), red dot shop ở lobby. Nhắc sò ở lobby (MascotClamReminder, sò chờ > 10 phút → mở shop), GuiGetFreeGold (cách nhận vàng: quà hằng ngày → shop). GuiDaily (28 ngày) KHÔNG port: client hiện tại không còn mở nó (showGuiDaily → medal shop). Test `tests/scene/test_daily_reminder.gd`. CÒN: vòng quay / chia sẻ ảnh / mời bạn trong GuiGetFreeGold.
    - [x] Profile (`scripts/profile/`): ProfileLayer 4 tab — Hồ sơ (RankingPanel huy chương, PROFILE_ACHIEVEMENT), Thành tựu (ACHIEVEMENT_INFO / FINISH / CLAIM, rương lớn), Trùng sinh (INFO_REBORN / DO_REBORN, RebornArmorial huy hiệu số, RebornLayer xác nhận, RebornInfoLayer bảng huy hiệu, RebornResultLayer), Danh hiệu (PERSONAL_RECORD_INFO protobuf / NOTIFY / CHANGE_TITLE, PersonalRecordIcon huy chương — dùng chung cho room / mini-game, album theo năm, popup chúc mừng); AvatarPopup (LIST_AVATAR / CHANGE_AVATAR), AvatarModule (cache avatar theo user id); red dot tab + avatar lobby, huy hiệu trùng sinh cạnh avatar lobby. Test `tests/scene/test_profile.gd`, `test_personal_record.gd`. CÒN: ProfileLayerWithMemberShip, NotificationLayer (thông báo đạt danh hiệu), hint hand album.
    - [x] Friend (`scripts/friend/`): FriendModule (list / action / search / gift / take gift / requests / notify / info / message), danh sách bạn (quà: nhận, tặng vàng free, tim / nhẫn), thẻ bạn (nhắn tin, xoá), cửa sổ thêm bạn (tìm theo ID + lời mời), soạn tin; nút bạn bè + red dot ở lobby. Gọi bạn vào bàn / vào phòng bạn (InviteFriendToBoardModule: trạng thái online / trong phòng, nút Gọi (đếm 10 s) / Vào, thẻ lời mời GuiInvitationToBoard xếp hàng, tự từ chối sau 15 s). Test `tests/scene/test_friend.gd`, `test_invite_friend.gd`. CÒN: menu con (mời bạn), mời Facebook, vào phòng ở server game khác, streak, khung HUD avatar.
- [~] Room (2026-10-20): `scripts/room/ui/RoomScene.gd` thay Room POC cho mọi ROOM_* screen — layout RmScreen, Background (ảnh, chưa bọt), 4 ghế `GuiUserInRoom` (vào/ra ghế, súng + đổi súng, xoay theo chạm, giật + lửa nòng, head point, vàng/level/sức súng, xoay bàn 180° cho ghế trên), bắn theo attackSpeed, đạn người khác, cá theo orbit, va chạm → FIRE, cá chết + vàng, thoát có xác nhận; danh sách súng (GunItem: khoá theo vàng/zone/level, đổi súng), hiệu ứng bắt cá (bong bóng + bay về súng), nhãn +vàng (BMFont reward_coin) / +exp (TextWithIcon), toast; hình cá theo skin mặc định: `tools/pipeline/gen_fish_visual.js` CHẠY các class cá JS trong sandbox (stub ghi lại lệnh) → `fish_visual.json` (spine atlas + transform/anim, hoặc danh sách frame + fps) cho 69/70 loại; Fish.gd dựng spine / frame anim từ đó (cache skeleton data). Chưa: Megalot (hình tĩnh); FestivalFish dùng theme mặc định (summer), chưa theo EVENT16_THEME. Bảng thưởng boss (2026-10-20): `tools/pipeline/cc_sandbox.js` (mini-Cocos ghi lại cây node) + `gen_board_layout.js` → `board_layout.json` (32 bảng); `ShareBoard.gd` dựng bảng bất kỳ từ đó (tên, thưởng, avatar, hiện/bay về súng/ẩn); `ShareBoardUtils` chọn bảng theo cá. Avatar (`scripts/system/avatar.gd`, tròn/vuông, ảnh URL + cache đĩa) ở lobby, ghế, bảng. Kỹ năng boss (2026-10-20, dở dang): gói INGAME_SKILL → kỹ năng trên ghế (SkillIngame, icon đếm ngược tròn), Phượng Hoàng bắn miễn phí, đạn Cá Hổ xuyên cá + gửi INGAME_SKILL_PIRANHA, đạn Lươn Điện lan + gửi INGAME_SKILL_SHOCKWAVE, đạn Pegasus + tốc độ bắn, bảng vàng buff (cộng dồn, hết buff bay về súng); lưới nổ khi trúng, cá nháy đỏ, tiếng trúng. Sheet chữ: chỉ nạp text-*-vn (trước đó -en ghi đè). Hiệu ứng "ăn" boss (2026-10-20): `scripts/room/ui/effect/` (EffectEatPhoenix + rung nền, EffectEatAura = cáo/cá hổ, EffectEatElectricEel, EffectEatPegasus dùng layout PegasusSkillEffect_N + particle mũi tên), catchFish theo đủ nhánh JS (GA/FOX/PIRANHA/EEL/PEGASUS/DRAGON/5 rồng + âm thanh), aura trên ghế (vòng lửa phượng hoàng, aura súng + lửa particle của cáo, cá hổ, lươn, pegasus), cá Cáo có aura particle + 3 lửa, Fox/Dragon.dead (ánh sáng + linh hồn), Fish.disappear; bảng vàng Pegasus (đếm tăng như runActionsPlus) + đồng hồ 00:0s khi buff còn ≤ 7 s. Test offline `tests/scene/test_room_skills.gd`. Lưới: cáo 3 lưới (đạn có đuôi cáo `createFoxTrail`), cá hổ, lưới điện ElecHit + rung nền. (Các mục còn thiếu ở đây đã làm ở các dòng con bên dưới.)
  - Vật phẩm trong phòng (2026-10-20): module Item lõi (`ItemConstants` sinh bằng `gen_item_constants.js`, `ItemData`, `ItemConfigData`, `ItemsManager`), kho đồ từ INVENTORY_LIST + thời gian/cooldown từ ITEM_CONSTANT_INFO (gửi sau login). Thanh vật phẩm `GuiSkillItemList` / `ButtonItemSkill` / `ItemSkill` (4/hàng, kéo ẩn/hiện, chạm = dùng, giữ 0.5 s = tự dùng, vòng đang dùng/cooldown, hết thì bỏ trừ 4 món luôn hiện), INGAME_USE_ITEM gửi/nhận, `ItemFreemode` (bắt đầu/kết thúc từng món), đóng băng (dừng đồng hồ cá, lớp băng, emo đóng băng/rã băng + tường lửa particle), x2 exp / chống bom (icon đếm ngược trên ghế), tăng tốc (đạn đôi, tốn x2), buff vàng (vòng sét trên ghế). Test offline `tests/scene/test_room_items.gd`, sandbox: dùng x2 exp thật. Hồng tâm (2026-10-20): khoá cá theo danh sách ưu tiên FishManager.listPri, chạm chọn cá / bỏ khoá, đạn chỉ trúng cá bị khoá (collision3Circle), lưới mở ở vòng tròn ngắm, đường chấm TargetLine, ngắm trước 0.5 s (getPosAutoFire2), người khác bắn kèm hordeId cũng hiện khoá; luồng chạm/tự bắn viết lại theo JS (TOUCH_MOVE / AUTO_AIM, autoFire). Bom (2026-10-20): OPEN_BOMB / BOMB_EXPLODE, EffectBomb (ngắm trên ghế, ném tới điểm ngẫu nhiên, dấu mục tiêu, vòng nổ, x5 = 5 quả + rung), bảng BombBoard / SuperBombBoard, cá chết lần lượt bay về súng. Triệu hồi boss (item Event16): chỉ hiện khi Event16 bật, giới hạn mỗi wave (toast) / mỗi ngày (notifyBot) kèm tên cá của theme. CÒN: tự bắn (code chết trong JS).
  - Lên cấp (2026-10-20): INGAME_LEVEL_UP → huy hiệu GuiLevelUp gần ghế, level trên ghế. UnlockGunPopup (2026-10-20, `scripts/room/ui/unlock_gun_popup.gd`): checkUnlockGun theo gunByLevel (nextGunPowerUnlock), ruy băng timeline "show", súng hiện lần lượt ("unlock" → "idle"), tự ẩn bay về ghế + chấm đỏ danh sách súng; test `tests/scene/test_unlock_gun.gd`.
  - Trang bị (2026-10-20): INGAME_EQUIMENTS → cánh (54 loại, `gen_wings.js` chạy Wings.create/WingEffectShow trong cc_sandbox, nay ghi cả **cc action**; phía Godot `CCNodeTree` dựng cây node + `CCAction` phát lại action bằng Tween — dùng lại được cho hiệu ứng dựng bằng code), đuôi đạn VIP (cầu vồng = `CCMotionStreak` port cc.MotionStreak, 50 loại đuôi frame từ `gen_trails.js`). Test `tests/scene/test_wings.gd`. Skin súng (105 loại spine, `gen_gun_skins.js` theo ghế × super mode → `GunSkin`: idle / shoot nhanh theo tốc bắn, mix animation, xoay vòng anim bắn). Test `tests/scene/test_gun_skins.gd`. HUD (viền avatar + đế súng theo item), gem (3 ô + dời nhãn level).
  - Super mode (2026-10-20): SUPER_MODE_INFO / INGAME_SUPER_MODE_CHANGE, nút chế độ trên bảng súng (`SuperModeItem`), sức súng x giá trị mode, vòng x5/x25 trên avatar + aura súng, đạn có glow power-up, hiệu ứng "Bản năng vô cực", số vật phẩm/lần theo cấu hình super mode, kiểm tra vàng tối thiểu (đổi súng rẻ hơn + thông báo). Sandbox: modes [1, 100, -10000].
  - Jackpot (2026-10-20): `JackpotInfo` (+ JACKPOT_INFO, setInterval/skin khi vào phòng, id + giờ xuất hiện từ gói horde, đóng băng dời giờ), `JackpotCrab` (cua vàng phòng thường: lốc xoáy, nhảy vào, đi qua lại, bảng thưởng nhấp nháy + đếm tăng, trúng đạn nảy + rơi xu, bị bắt vào bong bóng bay về người thắng, hết giờ thì lốc cuốn đi), va chạm đạn + FIRE, bảng JackpotBoard, vàng. Khoá mục tiêu jackpot (hồng tâm: chạm / tự nhắm khi không còn cá, đạn khoá chỉ trúng jackpot) xong, test `test_jackpot_target.gd`.
  - Hết vàng (2026-10-20): chạm/tự bắn không đủ vàng → huỷ super mode, hoặc đổi súng lớn nhất đủ vàng (getGunIdEnoughCurrGold), hoặc popup hết vàng; sau mỗi phát nếu thiếu thì đổi súng; OPEN_FIRE gửi sức súng gốc (không nhân mode). CÒN: PopupRuleManager.popupBankrupt phần offer / shop (chờ OfferModule, ShopModule).
  - Thanh tích luỹ ItemCollecter (2026-10-20): INGAME_ACCUMULATION → FreemodeData (scripts/room/logic/freemode_data.gd, MilestoneData) + scripts/room/ui/item/item_collecter.gd; JACKPOT_INFO accGold/isAccReset đẩy mốc; cá chờ ≥75 %, ăn ở 100 % (collectItem); ẩn khi mở list súng; nút vòng quay = hỏi rời phòng.
  - Skin cá theo theme phòng (2026-10-20): INGAME_FISH_THEME → RoomModule._fishSkins (fishType → skin item, ItemConfigData có fishType/spine/isSkinDefault); gen_fish_visual.js chụp thêm `skins` cho mỗi loại (36 skin khác mặc định, ItemUtils.getFishSkinAtlasFile từ items_config); Fish._initSprite dùng visual của skin (frame từ nhiều sheet → ResMgr.getFrame, spine đổi khi atlas khác); rời phòng xoá skin. Test tests/scene/test_fish_skins.gd. Skin nền (fish skin BACKGROUND đang mặc) xong.
  - Boss sứa Megalot (2026-10-20): `scripts/room/logic/megalot.gd` (Megalot extends Fish: spine intro→idle, đứng yên khi intro, luôn thẳng theo myRotation, bảng vàng đếm tăng + "+vàng" InteractAni, "+N" người, hàng avatar thêm/đổi liên tục + avatar của mình, đồng hồ mm:ss đỏ nhấp nháy ≤5 s) + `megalot_gacha_board.gd` (máy quay 20..40 avatar, easeOutQuart 4 s, dừng ở người thắng); RoomModule: MEGALOTT_GACHA_CHECK_VALID trước khi spawn, START/BOSS_INFO (hỏi mỗi 1 s, ẩn boss nếu 5 lần không trả), GACHA_INFO → bảng MegalotBoard + cộng vàng sau gacha (vàng chờ trừ khỏi OPEN_FIRE). Test `tests/scene/test_megalot.gd`.
  - Hết vàng dùng PopupRuleManager.popupBankrupt (session mini-game); BroadcastLayer gắn vào RoomScene.
  - Popup tổng kết GuiResultEndGame (2026-10-20): `scripts/room/ui/gui_result_end_game.gd` — boss đã bắt trong phiên (FreemodeData.catchFish qua RoomScene.onFishCaught, COUNTED_BOSSES), vật phẩm nhận (exp, vàng, kim cương, exp bonus...), màn đen, chạm/đóng/back → lobby; rời bằng nút vòng quay của ItemCollecter thì bỏ qua tổng kết (sendIngameLeaveZone(true)); toast lý do rời. CÒN: nút chia sẻ, thành tựu trong phiên.
  - Chat / emo (2026-10-20): `scripts/room/ui/gui_chat.gd` (GuiChat: 15 emo, 8 câu có sẵn, ô nhập LineEdit + lọc từ xấu `scripts/common/bad_word_config.gd`, lịch sử 11 dòng, tab danh hiệu = "chưa có", tab CHÍT CÁ cho bản test gửi "fish;id;percent"), btnChat bật/tắt; INGAME_CHAT → bong bóng chat cạnh ghế (lật theo phía) + lịch sử, INGAME_CHAT_EMO → emo bay lên nhún 3 lần rồi mờ, INGAME_SHOW_TITLE nhận (chưa vẽ). Test `tests/scene/test_room_chat.gd`. Danh hiệu (PersonalRecordIcon của session lobby): tab danh hiệu trong GuiChat (lưới 4 cột, chạm → INGAME_SHOW_TITLE), INGAME_SHOW_TITLE → huy chương bật lên cạnh ghế 2 s, danh hiệu mặc định hiện sau 1.75 s khi vào phòng. Icon khiên phá sản cạnh avatar (equipments SHIELD, xám khi đã nhận hỗ trợ hôm nay). Khôi phục sau tạm dừng ≥10 s (ScreenMgr onGamePaused/Resumed): chờ server (bỏ GET_HORDES/OPEN_FIRE), xoá cá, gửi emo mốc thời gian; echo ≤1 s → xin lại horde; 5 s không echo → đăng nhập lại.
  - Mèo Sấm (2026-10-20): `scripts/room/logic/thunder_cat.gd` (ThunderCat extends Fish) — bị bắt thì chờ; INGAME_SKILL THUNDER_CAT_SKILL → anim "catch" (0.7x), rung bàn, mọi cá bị sốc (Fish.affectShock: đứng yên + anim x4, `blockMove` chung ở Fish), gửi INGAME_THUNDER_CAT_SKILL danh sách cá; phản hồi → vàng, bảng mèo sau 1.2 s, cá bay về súng lần lượt, hết sốc sau 3 s. Test `tests/scene/test_thunder_cat.gd`. Khiên chống bom/sốc (2026-10-20): Fish.isAntiBomb theo CONSTANTS ANTI_BOMB_FISH_IDS (bom và mèo bỏ qua các cá đó), shieldUp 3 glow cộng màu + emoTroll (bong bóng chế giễu của boss) 0.3 s trước khi bảng bom/mèo hết. Khiên + emo cho jackpot (JackpotCrab.isAntiBomb/shieldUp/emoTroll), phần hình gom ở `scripts/room/logic/anti_bomb_fx.gd`. Jackpot spine (2026-10-20): `scripts/jackpot/jackpot_spine.gd` (JackpotSpine extends JackpotCrab: Rồng/Long Cung, Sư tử/VIP vàng, Rùa/VIP bạch kim — appear → idle + bảng bật, disappear, nháy đỏ khi trúng, bảng/emo riêng); RoomScene chọn theo JackpotInfo skin. Test `tests/scene/test_jackpot_skins.gd`.
  - Sư Tử / Lân (2026-10-20): `scripts/room/logic/lion.gd` (Lion extends Fish) + `scripts/room/ui/effect/effect_active_lion.gd` + GuiUserInRoom.addExtraGunLion — bị bắt: bảng vàng, bay về ô súng phụ, hiệu ứng kích hoạt, gầm + AOE mỗi 1.5 s (cá nháy + lưới lân), chủ gửi INGAME_LION_AOE mỗi LION_BOSS_INFO.timeSendAOE; cá do lân bắt (FIRE lionHordeId / INGAME_LION_AOE) bay vào lân, cộng bảng; INGAME_SKILL_UPDATE đặt bảng; hết LION_AOE → lân rời, INGAME_BOARD_INFO (LION/PEGASUS/rồng mặc định) trả vàng + bảng. Vàng hiển thị trừ vàng lân/gacha; THUNDER_CAT/LION không cộng vàng ngay khi bắt (như JS). Test `tests/scene/test_lion.gd`.
  - Rùa vòng quay (2026-10-20): `scripts/room/ui/turtle_wheel.gd` (TurtleWheel: 8 ô xếp theo ORDER_IDS, glow + zoom, quay 50→700°/s, dừng 5 s quartic-out + 2 vòng đúng hệ số server, chữ thưởng chạy theo ô dưới kim) — tôi bắt rùa: vàng chờ (_turtleBossGold, trừ khỏi vàng hiển thị) → INGAME_WHEEL_BOSS_MULTIPLE → vòng quay → bảng WheelBoss + cộng vàng (vào lân nếu lân bắt); người khác: bảng ngay. Test `tests/scene/test_turtle_wheel.gd`.
  - Gacha Rồng (2026-10-20): `scripts/room/ui/dragon_gacha_layer.gd` (DragonGachaLayer + Effect_Choose, cấu hình 5 hệ METAL..EARTH) — tôi bắt rồng hệ: vàng chờ → INGAME_DRAGON_WHEEL → spine asia_dragon (skin hệ) "start2", aura nhảy 2 ô/bước mỗi 0.19 s, dừng đúng hệ số, phóng to → cộng vàng (vào lân nếu lân bắt) + bảng; người khác: bảng ngay. Test `tests/scene/test_dragon_gacha.gd`. Bảng Dragon5Board: ShareBoard.createDragon5(boardType) dựng từ layout tscn BoardConst 12..26 (sống 7 s).
  - Megalot dùng AvatarModule (session lobby): ảnh avatar ngẫu nhiên từ storage, url người chơi qua checkAndSendAvatarReq.
  - Bảng thưởng (2026-10-20): getBoardClass theo boardType rồng (Super/Big/Angel/Demon/Mecha/Small) và jackpot theo skin (Crab/Dragon/Lion/Turtle). FestivalFishBoard chụp được (cc_sandbox thêm Node.clone + UIUtils.get/setPositionByPercent; 35 bảng). CÒN: bảng rắn (thị trường IN), avatar trong vòng tròn bảng festival, theme EVENT16.
  - Bảng: widget "+N%" buff (`scripts/room/ui/board_bonus_widget.gd`: BoardBonusWidget thường/bạo kích + icon buff theo ItemsManager.getAffectedBuffForFishId từ effect2New, BoardHighlightGoldWidget đếm vàng từ gốc lên thưởng) — ShareBoard.setBonusPercent. Bọt nước nền phòng (bubble.plist, bật/tắt 2.5 s). PopupLionRefund: JS không gọi → bỏ.
  - Tương tác (2026-10-20): INGAME_USE_ITEM vật phẩm INTERACT → `scripts/room/ui/effect/interact_fx.gd` (hoa/tim/nhẫn bay + nhịp + "+vàng", gạch + kính vỡ, mắm tôm + emo mặt nạ, ném tiền: linh vật + thẻ + particle tiền + emo bị ném, lì xì 2 bên) — người nhận được vàng item, người gửi trả money. Test `tests/scene/test_room_interact.gd`. InteractPopup (`scripts/room/ui/interact/interact_popup.gd` + `interact_profile_tab.gd`): chạm avatar người khác → hàng người chơi (mình đầu, mũi tên chuyển), avatar/tên/level/vàng/cờ/khung membership/kết bạn, hàng vật phẩm gửi (giá vàng hoặc số lượng, khoá khi xem chính mình), tab hồ sơ (trùng sinh RebornArmorial, VIP, làng chài, ngoại trang permanentSkins + huy chương từ INGAME_PROFILE_INFO — RoomModule xin khi có người vào).
  - Triệu hồi boss (2026-10-21): INGAME_SKILL SUMMON_BOSS → `scripts/room/ui/effect/effect_summon_boss.gd` (spine + gầm), giới hạn mỗi wave theo val2 của item, wave mới mở lại.
  - Sticker skin súng: gen_gun_skins.js giữ onCaughtBoss/onBankrupt (57 skin), GunSkin.onCaughtBoss/onBankrupt gửi chat emo sticker (theo mode / superModeId).
  - HUD spine VIP (vàng / bạch kim / kim cương): Avatar nhận viền Avatar_VIP_*_Round/_Square → chạy spine VIP ("round"/"square"), ẩn viền; GuiUserInRoom.updateHud thay avatar mới vừa imageAvatar, trả lại avatar thường khi bỏ HUD; nút btnInventory trên ghế → QuickInventoryPopup (session lobby). Test `tests/scene/test_spine_hud.gd`. Huy hiệu reborn / guild trên ghế: bỏ qua — imagePosReborn không có trong GuiUserInRoom.json, _addGuildMedal bị comment trong JS.
  - Chạm / hết vàng: vòng chạm room_touch_circle (pool 5), đang choáng → toast TXT_STUNING (2 s/lần), hết vàng khi tự ngắm ở super mode chỉ huỷ mode 1 lần (autoFireAndNotEnoughGold), còn hỗ trợ vàng ngày thì chờ vàng vòng quay rùa trước khi hiện popup phá sản. Bom bị khiên chặn (INGAME bomb blocked) → EffectAntiBombLayer (timeline "anim" của EffectAntiBombLayer.tscn, khói plane_smoke, glow cộng màu, lật theo ghế). Test `tests/scene/test_room_touch.gd`.
  - Lươn điện lan: getEffectedFishes vẽ tia Electric2_Fx từ điểm trúng tới từng cá (0.5 s), cá bị giật (ElecHit + quẫy x4 0.5 s), lan cả jackpot (bán kính 0.3 khi trúng jackpot). Test trong `test_room_touch.gd`.
  - Đạn sự kiện EVENT_SUN: vệt ParticleSun (`CCParticleSystem.createSun`, preset cc.ParticleSun) bám đạn, trúng → particle star_net cộng màu; lưới đạn sư tử đặt theo điểm ngắm tự động (getPosAutoFire2).
  - BoardInfo: người được bảng nhận tổng vàng server (updateGoldFromServer — trước đây thiếu); bảng rồng lấy hordeId đã cache lúc bắt (cacheShareBoardHordeId / consume, 20 cái gần nhất); có buff mà vàng hiển thị về 0 thì bảng Pegasus lấy vàng server.
  - Cá cóc vàng (FISH_COC) trúng mà chưa chết: nhả xu (khung xu_ nhảy ra, bay về súng, tổng "+vàng" gộp 2 s), sư tử ăn thì cộng vào bảng sư tử; bắt cá thưởng lớn (> 150 × súng nhỏ nhất) → bùng lửa particle dưới cá. Test trong `tests/scene/test_room_touch.gd`.
  - Vào phòng (2026-10-21): showBeginEffect (đèn chiếu đen mở từ góc ghế mình, mũi tên room_guideline nhích về súng, toast "Vị trí của bạn"), gợi ý freemode (GuiCallOut trên cá ngẫu nhiên mỗi 60 s, HINT_1..8, tới level tutorialLimitedLevel), popup súng mở khoá sau nạp tiền (RoomModule.saveUnlockGunPowers / popupUnlockGuns — chờ ShopModule gọi setSaveUnlockGunPowers khi pay success). Không port: quà tân thủ / tutorial (server tắt). Test `tests/scene/test_room_begin.gd`.
  - Sư tử (2026-10-21): sư tử ăn jackpot (nhánh sư tử xét trước jackpot như receiveFireMsg — cua jackpot vào bong bóng bay về sư tử, vàng cộng vào bảng sư tử); quà sư tử (LION_BOSS_INFO gifts) bay từ giữa màn về mọi ghế khi bảng sư tử kết thúc + "+N" + vào kho. MiniJackpot (cá sấu) không port: market vn không có sheet mini_jackpot_swim. Đếm giờ mắm tôm chồng (startCountdownTimeOverlapMamTom) là code chết trong JS.
  - Server đổi súng (INGAME_CHANGE_GUN proto 1051 → onUserChangeGunPower: gunPowerToGunInfo tách súng + super mode); súng gợi ý từ lobby (setGunPowerSuggest / checkAndChangeGun, toast txt_gun_invalid); LuckyStar trong phòng: icon cột trái (LuckyStarManager.addRoomIcon), vàng thưởng đếm tăng trên ghế (updateGoldFromLuckyStar).
  - Thu token / vật phẩm trong phòng (API cho module sự kiện, guild, card): collectEventToken, highlightEventIcon, animEarnEventToken, collectItem + getDesNode, collectGuildLeagueTokens, collectCardCollectionBossFreeChestReward, GuiUserInRoom.earnItem, ItemUtils.getItemImageSmall. Gắn token Event15/16/35 / guild league theo fish khi các module đó port.
  - Vào bàn thấy người chơi đang có skill (updateSkill theo skillType: sư tử quay lại thành cá sư tử mới trên ô súng phụ — addLionSoul; phượng hoàng / cáo / cá hổ / lươn), huy hiệu trùng sinh mini trên ghế (_initReborn, dời nhãn level khi có gem). Nút vòng quay trên thanh thu thập: rời bàn rồi sendWheelEnterRequest.
  - Bot freemode (2026-10-21, `scripts/bot_freemode/`): server dev BẬT GAME_FUNCTION.USE_BOT_CLIENT. Mỗi 30 s, nếu chỉ còn mình là người thật thì sau 3 .. 6 s xin người chơi ngẫu nhiên (PROFILE_AVATAR user -1 → BotFreemodeManager.addBotInfo), tối đa 2 bot. BotModule ngồi ghế trống và chơi qua chính các handler của phòng bằng gói giả lập (vào bàn, đổi 1 trong 3 súng lớn nhất trả được, bắn cá ngẫu nhiên / cá hồng tâm, x2 exp / hồng tâm / tăng tốc, emo cuối wave, tặng hoa cho bot kia hoặc cho mình qua INGAME_BOT_SEND_ITEM, rời bàn); đạn bot bắt cá phía client theo hitRate (chỉ cá CatchableByBot, cóc vàng chỉ nhả xu); có người thật vào thì bot rời; báo BOT_NUM. Test `tests/scene/test_bot_freemode.gd`, live `tests/scene/live_room_bots.gd` (đã chạy OK trên dev).
  - Auto shoot (ItemAutoShootData, AutoShootPopup...): KHÔNG port — mọi lối vào đều chết trong JS: login không còn xin ITEMS_AUTO_SHOOT_INFO (LoginManager comment), popup chào bị comment, nút trên thanh vật phẩm chỉ hiện khi có giá từ gói info đó. Làm lại nếu server / client bật lại.
  - Cá xuất hiện (Fish.appear khi vào wave, 2026-10-21): viền vàng (shader `shaders/outline.gdshader` = ShaderUtils.yellowOutline) cho cá được buff tiên tri tăng thưởng (getAffectedBuffForFishId) lúc buff chạy, bật / tắt theo ITEM_BUFF_TOGGLE_STATE (RoomModule phát khi dùng buff / hết giờ); Pegasus: animation init → idle khi xuất hiện, move_out khi rời, vệt particle pegasus_yellow / blue (Thiên Mã / Thần Mã). Megalot appear không còn gọi 2 lần.
  - Bóng cá (haveShadow / updateShadow, chỉ có trên native trong JS): 14 loại cá nhỏ dạng frame có bóng tối lệch theo nguồn sáng ở gốc bàn (×150/145); ẩn khi bị bắt. Ở market vn cả 14 loại là spine skin nên (như JS) không hiện bóng. Không port: dấu wanted (coupon tutorial / guild league), chat của cá (tutorial).
  - Bong bóng bắt cá theo đạn VIP (FishBubbleFiles, 51 loại, `scripts/room/logic/fish_bubble_files.gd` sinh từ JS): nhỏ / to theo thưởng, super / super2 khi super mode, type 1 cộng màu, type 4 tô #FEF91B; sư tử (không do bom) bong bóng to mặc định. performEffectCatch nhận ghế người bắt (canon) + fromBomb.
  - Cóc vàng: aura xoay phía sau (Coc.loadAuraAnimation), cóc phóng 1.4 như JS (trước đây 1.0); Rồng ở phòng VIP vàng / hoàng gia mang hiệu ứng frame DragonAnim_ (Dragon._addEffect); lật hình cá notRotate / flipX giữ nguyên độ lớn scale của sprite.
  - Gửi LION_BOSS_INFO mỗi lần nhận GAME_FUNCTION như JS (trước đây port không bao giờ xin: nhịp AOE / quà sư tử luôn mặc định; server dev hiện trả 1.0, không quà). Popup đánh giá (INGAME_RATING, `scripts/popup/PopupRating.gd`): Google Play / Like fanpage sau delay, hỏi "Bạn thích game?" trước khi server yêu cầu, trả lời có / không. Test `tests/scene/test_rating_popup.gd`.
  - ITEMS_ACTION_CONSTANT (1167, server gửi sau login): `scripts/item/items_network_handler.gd` đổ thuộc tính item (type → value) vào ItemConfigData + danh sách skin có bản bí mật. Trước đây port không xử lý gói này nên mọi chỉ số skin (tốc bắn, giảm vật phẩm super mode, ...) luôn bằng 0; live dev: 304 item có thuộc tính.
  - Prophecy (Tiên tri): XONG bởi session event (`scripts/prophecy/`, test `tests/scene/test_prophecy.gd` theme 0/1/2) — server dev chưa chạy nên chỉ test offline; gói nạp tiền / kênh thanh toán chờ ShopModule (GĐ3). Probe: `tools/scripts/probe_prophecy.gd`.
  - Event16 (lễ hội trái cây, đang chạy trên dev; d8 nhường): `scripts/event/event16/` — Event16Constants (trái cây, mã đổi quà, theme), Event16ThemeConfig (e16_theme_config.json, theme từ CONSTANTS EVENT16_THEME), Event16Data (đổi quà, trái cây theo sức súng, tỉ lệ rơi gộp súng super mode, rare pity), Event16NetworkHandler (INFO → ENTER, FRUIT_DROP, EXCHANGE, GACHA, DROP_RATE; protobuf), Event16Manager (getFrame theo sheet của theme vì các theme trùng tên frame, layout theo thư mục theme, spine cá theo theme), Event16Item (icon sảnh + cột trái phòng). Trong phòng: cá lễ hội đúng spine theme + bong bóng trái cây đổi theo súng của mình (ON_GUN_CHANGED / super mode), bảng FestivalFishBoard theo theme (tiêu đề, avatar, tên) + trái cây rơi kèm, hết bảng trái cây bay về icon Event16; bảng thường giờ có setBonusPercent. Live dev: 9 phần đổi quà, 22 mức súng. Event16Layer (màn đổi quà theo theme: trái cây của mình, các hàng đổi quà với -/+ giữ để lặp, nút đổi, dòng bảo hiểm rare pity, đồng hồ, cuộn tới hàng đổi được) + Event16Views; Event16Manager.retheme sửa texture layout bị converter gán nhầm sheet theme khác (trùng tên frame). Test `tests/scene/test_event16.gd`. Popup tỉ lệ rơi (Event16TokenRatePopup: mỗi mức súng / dải súng super mode, tick trái cây rơi được, cuộn tới súng của mình) + hướng dẫn (Event16Tutorial: 3 bước hiện dần, dòng tỉ lệ). Gợi ý vật phẩm khi chạm phần thưởng (ItemHintDelegate; hộp mù → BlindBoxManager info). Theme TET mở bằng timeline "show" của layout. CÒN: nút Mua (chờ ShopModule).
  - Bảng nàng tiên cá vàng theo skin cá (MermaidBoard.setFishSkinId): gen_board_layout.js sinh thêm "MermaidBoard@5404/5405/5406" (ảnh room_catch_tiencavang_1..3 + bố cục riêng), showShareBoard(fishSkinId) chọn biến thể; board_layout.json 38 bảng.
  - Megalot: người thắng ở phòng khác → ShareBoardUtils.showShareBoardOther (tên từ gói, avatar qua AvatarModule, bay lên đỉnh màn hình).
  - Được bạn gọi sang phòng khác: RoomModule đăng ký InviteFriendToBoardModule.subscribeOnAnswerAccept (getLayer = RoomScene), nhận lời → rời phòng (không tổng kết) + joinRoom ngay, hoặc chờ hết skill / buff vàng / băng / ngắm / tăng tốc / x2 exp (sau khi nhận vàng buff).
  - SuperModeConfirmPopup (`scripts/room/ui/super_mode_confirm_popup.gd`): item trong super mode config đang dùng chặn đổi mode (ItemSkill.canChangSuperMode) → popup; Có = tắt tự dùng + INGAME_INACTIVE_ALL_ITEM, phản hồi về thì đổi mode (hoặc súng đang chờ); "Không hỏi lại" theo ngày (UserData).
  - doChangeGun đủ như JS: không đổi khi đang có skill boss; ở super mode mà item chặn → SuperModeConfirmPopup (súng chờ gunIdWating); súng mới không đủ vàng tối thiểu của mode → tắt mode trước rồi mới đổi súng (TXT_SUPERMODE_UNSUPPORT_GUN / NOT_ENOUGHT_GOLD).
  - Số item tiêu hao ở super mode: trừ % từ skin có BONUS_USE_ITEM_SUPER_MODE (ItemsManager.getItemsBuffWithAttributeType), trần MAX_DECREASE_ITEM_PERCENT.
  - IconUnlockFeature (`scripts/room/ui/icon_unlock_feature.gd`): tính năng sắp mở cạnh ghế (2.4 s sau khi vào, ẩn sau 5 s, +100 px khi có ngọc); lên cấp tới mốc → khoá rung, mở, 3 sao bay, lật sang tính năng kế (RoomModule.checkUnlockFeature trong showGuiLevelUp); UnlockFeatureData.getIconFeatureById.
  - Item buff (`scripts/room/ui/itembuff/`: GuiBuffItemList, ItemBuffWidget, ItemBuffEffect): buff theo map ở mép phải (ItemsManager.getBuffItemsForCurrentMap, bỏ buff cá không có trên map), chạm = PROPHECY_USE_BUFF, giữ 0.5 s = tự dùng, vòng xanh khi đang dùng / xám khi hồi, "-n" khi tiêu; buff xung đột xám (FreemodeData conflict config), FreemodeData.ItemBuff đang chạy (getBuffInfo), hết giờ → bỏ khỏi danh sách khi hết số lượng; hiệu ứng buff giữa màn hình (BUFF_ITEM_COST / TIME_ACTIVE bay về item bar); gập còn 2 mục. Tốc độ bắn + skin theo BONUS_ATTACKS_SPEED. Test `tests/scene/test_buff_items.gd`. BUFF_TIME_ACTIVE kéo dài thời gian dùng item (vòng xanh), BUFF_ITEM_COST giảm item tiêu hao ở super mode. CÒN: BUFF_GUILD_SCORE khi chưa có guild (quick join), VIP SUPER_MODE_BOOSTER.
  - Hoa hồng miễn phí trong popup tương tác: GET_HORDES (playerList của mình: roseAmount / roseBonusAt) → ô hoa hồng n/9, +1 mỗi 60 s theo giờ server, thanh tiến trình _imgToFreeItem; kho đồ không ghi đè số hoa hồng miễn phí.
  - PopupBigAvatar (`scripts/room/ui/interact/popup_big_avatar.gd`): chạm avatar lớn trong popup tương tác → avatar trong khung hội viên theo cấp; hội viên lướt qua người chơi trong phòng (popup tương tác chọn theo), chưa hội viên → panel khoá + "Nạp Ngay" (MemberShipModule.showPopup).
  - StreakFireIcon (`scripts/streak/streak_fire_icon.gd`, dùng chung; StreakManager để session lobby): lửa streak + số ngày dưới avatar trong popup tương tác (người khác: profile streakLevel; mình: StreakManager khi có). InteractUserAvatar lấy `_root` theo đường dẫn (StreakFireIcon.tscn lồng bên trong cũng có `_root`).
  - Hint trong tab hồ sơ của popup tương tác (ItemHint nổi trên popup, tự ẩn 4 s): trùng sinh, làng chài (hạng thi đua), từng gói VIP (đã có / chưa), huy chương BXH (nhóm + hạng từ Rank_<nhóm>_<hạng>.png), skin theo item id (không còn bấm nhầm thử đồ).
  - DragonGachaLayer: aura chạy kéo vệt ParticleSun (life 0.2, size 150).
  - Đạn x2 (tăng tốc) với trail VIP khung hình: đạn clone lùi 0.4 viên, trail lấy anchor clone (gen_trails.js thêm cloneAnchorX/Y theo BulletTrail.setAsCloneTrail, 270 mục).
  - GuiRoomLayoutFeature (`scripts/room/ui/gui_room_layout_feature.gd`): cột icon tính năng mép trái (55 %, scale 0.81), hàng 90 px, icon nhiều hàng (getNIcons), gập còn icon preferred; API `RoomScene.instance.addFeatureNode(node, preferred)` cho các module khác. Test `tests/scene/test_room_features.gd`. QuestIcon (session lobby) đầu cột; EventItemStreak trên đỉnh cột qua hook StreakManager showFreemodeStreakIcon / hideFreemodeStreakIcon (chỉ khi quest giữ lửa claim được, streak đã mở). CÒN: offer container, Event14/15/35, guild quest — của module tương ứng (LuckyStar, Event16 xong).
  - Bảng thưởng: xu bung (ShareBoard.effectCoin → ActionUtils.showEffectExploreGold, numCoins theo bảng) khi hiện.
  - Nút info trên ghế → GuiSuperModeTutorial (`scripts/room/ui/gui_super_mode_tutorial.gd`): vàng / súng tối thiểu (getSuperModeMinGunPower), các mode x10 / x25 theo zone, "chạm để đóng" sau 1.5 s.
  - Chạm item đã hết trên thanh item: medal shop có bán → MedalShopQuickBuyPopup, không thì "không đủ item".
  - Tip trên thanh item (NotificationItem): "giữ để tự dùng" mỗi lần vào phòng; dùng hết hồng tâm / tăng tốc → "Hết X, nhấn vào đây để mua" + bàn tay chỉ nút "+" (1 lần / user, UserData), bấm "+" thì tip biến mất.
  - Bảng tổng kết: "Thành tựu đã đạt được" (FreemodeData.achievementFinished({icon, description}), mỗi icon 1 lần / phiên; ô AchievementFinished chỉ icon). Cần AchievementNetworkHandler (session lobby) gọi khi ACHIEVEMENT_FINISH.
  - Ô item: số "x/hệ số" chạy từ hệ số cũ sang mới trong 0.3 s khi hệ số super mode đổi (updateItemFactor).
  - Loại phòng (map-saga/view/room): RoomScene.createForScreen(id) — VIP vàng / bạch kim (nền 5 / 8, nhạc VIP, đóng phòng theo INGAME_KICK_ROOM_VIP), aquarium (nền 6, HUD 0.8), dragon palace (nền 7, scale 0.9, thoát → xin lại danh hiệu); nhạc nền phòng (_playMusic). Test `tests/scene/test_room_variants.gd`. VipBuyPopup khi bị đá khỏi phòng VIP: xong (INGAME_KICK_ROOM_VIP).
  - Bảng sao của bàn (resetStarBoardInGame): "n★" (starInRoom của ZONE_INFO) trên room_star_level_bg ở 17.5 % chiều cao; RoomScene.channel.
  - Thông báo trong phòng qua NotificationLayer: nhặt item (ItemCollecter), người chơi rời phòng, notifyBot cho lỗi dùng item (giới hạn / bị chặn / SUMMON_BOSS_BLOCK / thất bại) và choáng.
  - Khoá item buff: skill boss / phượng hoàng của mình khoá buff; hết skill (deactiveBossSkill) hoặc hết BUFF_GOLD → mở lại (checkToUnlockBuffItems) + tự dùng lại, cooldown buff 25/50/100.
  - Mua nhanh huy chương: btnQuickBuy → MedalShopQuickBuyPopup (session lobby), hook getQuickBuyTargetPosition / onQuickBuyItemArrived.
  - Gói server gửi trong phòng mà client chưa xử lý (đo bằng `Net.unhandled`, in ở cuối `flow_login_lobby_room.gd`): (hết các gói room đã thấy trong sandbox).
- [~] Room đầy đủ: mọi loại cá (FishType, spine fish, festival, piranha, thunder cat, lion, eel, pegasus, turtle-wheel, megalot boss...), gun + gun-skin, bullet/laser/trail/net, skill, item buff, super mode, wings, board, user-in-room, chat/emo — (2026-10-21) gần đủ, xem các dòng con của Room. CÒN: tutorial trong phòng (server tắt), icon offer / event trong cột trái (module tương ứng); bot freemode xong; auto shoot bỏ (code chết), guild medal, share ảnh (ShareImageModule)
- [ ] Reward/coin fly/jackpot/broadcast, effect chung
- [~] Tutorial / tutorial_new, unlockFeature — (2026-10-21) `scripts/tutorial/tutorial_data.gd` (TutorialData: trạng thái từ TUTORIAL_INFO v1 / TUTORIAL_INFO_NEW v2, inTutorial(), canUseItemFreeMode), test `tests/scene/test_tutorial_data.gd`. KHÔNG port luồng tutorial (TutorialLayerVersion2, nhiệm vụ, popup quà): server dev không gửi gói tutorial cho tài khoản mới (`tools/scripts/probe_tutorial.gd`), JS lobby cũng đã comment popupConfirm. Làm lại nếu server bật.
- [ ] Fish-lib

**M1**: một user mới có thể login → lobby → vào phòng chơi đầy đủ như bản Cocos.

### Giai đoạn 3 — Kinh tế & profile (4–6 tuần)
- [ ] Shop, payment (IAP Google/Apple + kênh web), offer/offer-coupon/popup queue, gift-voucher
  - [~] Offer (2026-10-21, session bb): `scripts/offer/` OfferConstant, Offer (+ Item, Premium gộp nhóm PREMIUM_NEW), OfferData, OfferNetworkManager (OFFER_INFO; xin MAIN_MENU khi đăng nhập, phòng tự đẩy FREEMODE), OfferManager (showOffer / createIcon(s)), OfferIcon (bảng theme icon 1–21, spine 10/11), OfferIconContainer, OfferLayer (layout base / spine, theme 1–11: tên, gợi ý, đếm ngược, vật phẩm chính + thưởng + gợi ý vật phẩm, tem % ≥ 300), OfferPremiumLayer (19–21: hai gói), OfferNodePay (API giữ nguyên: setPrice / setParentNode / setLogCallback / buyCurrentPack). Icon ở cột offer 1 của lobby (dưới ranking) và đầu cột tính năng trong phòng. Sandbox: Siêu Hải Tặc (theme 4 / icon 6) + Ngọc Ngà Châu Báu (premium 21). Test `test_offer.gd`, `live_offer.gd`. CÒN: thanh toán (ShopModule / PaymentQuickPayAPI: nút mua báo "chưa hỗ trợ"), token theo gói + kênh, đổi vàng/KC, coupon offer, offer wheel, offer churn / payment channel / first pay, PopupRuleManager offer khi hết vàng.
- [ ] Inventory, item, profile, avatar, VIP, member-ship, mail, daily, quest, streak, channelMission
  - [x] Streak (2026-10-21): StreakManager + StreakPopup, StreakDailyRewardPopup (lịch tuần, thanh lửa nối chuỗi), StreakRewardPopup (quà mốc), StreakUpPopup (về sảnh khi xong nhiệm vụ trong phòng). Bỏ StreakMPPopup (JS không dùng). Test `test_streak.gd`, `test_streak_up.gd`.
  - [x] VIP (2026-10-21): `scripts/vip/` VipData / ItemVipCoupon / VipNetworkHandler (protobuf info, mua gói, nhận quà ngày, chọn loại quà) / VipManager; VipPopup (tab gói, quyền lợi + tip, quà nhận ngay / hằng ngày, coupon, thời hạn), VipUnlockPopup, VipBuyPopup (bị kick phòng VIP), VipDailyGiftBox trong popup Giữ lửa. CÒN: VipNodePay / nút thanh toán (chờ shop). Test `test_vip.gd`.
  - [x] Gift voucher (2026-10-21): `scripts/gift_voucher/` (GIFT_VOUCHER_INFO, tìm voucher theo giá / gói / tốt nhất, thẻ voucher, tooltip quà, tab Voucher trong túi đồ — nút tab ẩn như JS, mở từ heo đất). Test `test_gift_voucher.gd`. channelMission: bỏ qua (icon không gắn ở đâu, chỉ còn popup hướng dẫn mở từ shop → làm cùng shop).
  - [x] QuestIcon (icon nhiệm vụ cho cột tính năng trong phòng + sub menu). Thành tựu hoàn thành → NotificationLayer + FreemodeData (tổng kết phòng).
- [ ] Medal-shop, gun-skin exchange, replaceItems, blind-box, reward-item
  - [x] Blind box (2026-10-21): `scripts/blind_box/` BlindBoxManager (5001–5005: thông tin hộp, mở, mở nhanh, đổi mảnh), RewardOpeningQueueManager (dùng chung), popup gacha / thưởng / ghép mảnh / thông tin hộp. Mở tự động khi nhận hộp: chờ ItemsManager gọi `interceptAddItem`. Test `test_blind_box.gd`.
  - [x] Ranking (2026-10-21): `scripts/ranking/` RankingNewModule (1721 info, 1722 thưởng, 1723 danh sách), bảng xếp hạng (ScrollList, dòng của mình, thẻ người chơi qua friend search), popup welcome / hướng dẫn / chúc mừng / mascot, icon ở lobby. Hiệu ứng lên hạng hiện là cuộn + pop (TODO hoán đổi từng dòng). Test `test_ranking.gd`.
  - [x] Survey (2026-10-21): `scripts/survey/` SurveyManager (5031 info, 5032/5033 trả lời, 5034 quà), SurveyConfig (3 khảo sát VIP / đập heo voucher / world boss), popup khảo sát (chào, câu hỏi rẽ nhánh, ô nhập chữ, cảm ơn), icon ở cột offer 2 của lobby (`relayoutOffer2`). Khảo sát offline (3022) bỏ qua vì JS lobby không dùng. Test `test_survey.gd`.
  - [x] Lobby (2026-10-21): hàng đợi popup (`_addFuncToQueue` / `_checkFuncsQueue`: lần vào đầu -> changelog, offer, banner event, E25, check-in, hết hạn vật phẩm, kỷ lục; các lần sau -> streak up, tip pinball), popup hết hạn vật phẩm + `ItemsManager.getItemFromFeature`, pinball (X, mở khoá, tip), icon streak, tem sale medal shop, nhạc nền, vật phẩm / thành tựu bay về từ phòng. Thêm: popup mở khoá tính năng, coupon VIP (nhận / sắp hết hạn), cảnh báo (REFUND_WARNING, PopupInstruction). Còn: UserNodeInfo, trợ lý, tooltip huy chương, guild / shop / membership.
  - [x] Shop (2026-10-21, thị trường VN): `scripts/shop/` ShopModule (gói tin shop info / kết quả mua / SMS / ATM / mobile money / ZaloPay / thẻ Zing / nhà mạng / khuyến mãi ZaloPay), ShopModuleData, PaymentQuickPayAPI, màn shop GuiShopBase (tab kênh) / GuiShopTab / GuiShopPack (bonus, token event, giảm giá ZaloPay, offer), form thẻ Zing, chọn nhà mạng SMS, mobile money, hướng dẫn VietQR, banner + icon khuyến mãi ZaloPay ở lobby. Chưa: Google / Apple IAP (native), kênh của thị trường khác. Sandbox hiện chỉ trả kênh IAP cho client này nên shop không có tab (giống bản web JS). Test `test_shop.gd`, `test_zalopay_banner.gd`, `live_shop.gd`.

### Giai đoạn 4 — Social (3–4 tuần)
- [ ] Friend, inviteFriend, ranking, guild (client network riêng), shareimage

### Giai đoạn 5 — Nội dung lớn (chạy nhiều agent Claude Code song song, mỗi agent một module)
- [ ] Endless-boss
- [ ] Map-saga, prophecy, wheel, luckyStar, pickLuck, slot-machine, survey
  - [x] Lucky star (2026-10-21): `scripts/lucky_star/` (info / next / start / result / claim / unlock / refresh, icon cột phòng, popup nhiệm vụ / hoàn thành / thất bại — bản "big gun" như JS). Test `test_lucky_star.gd`.
  - [x] Wheel = Pinball (2026-10-21): `scripts/wheel/` màn SCREEN_ID.WHEEL, bi chạy theo quỹ đạo tính sẵn `pinball_orbit.bin`, 12 ô quà, hệ số, tự động, thanh mốc tích lũy + popup mốc. Nút ở sảnh + mục nhận vàng miễn phí. CÒN: popup tổng kết (GAME_FUNCTION tắt), cheat/debug quỹ đạo. Test `test_pinball.gd`.
  - Ghi chú converter: frame có tiền tố thư mục trùng tên sheet (`streak/...`, `pinball-milestone/...`) bị mất texture trong .tscn; panel `UserData="IgnoreFill"` vẫn bị tô màu. Hiện gán lại trong code.
- [ ] Card-collection
- [ ] Mini-game
- [ ] Event: **ưu tiên event đang live và lên lịch gần**, event đã tắt port sau hoặc bỏ nếu server không còn bật
  - Session "event" (2026-10-20/21, `scripts/event/`, `scripts/reward/`; test offline `tests/scene/test_event15/22/23/24/25/27/28/30/31/33/35.gd`, `test_prophecy.gd`, live `live_event30.gd`, `live_event25.gd` user 77): khung event (RootEventData/Manager, EventRankingData, grand prize, milestone popup, ranking rows, tutorial, menu lobby + danh sách event đang bật), reward (ItemCell, ClaimItemLayer, InboxRewardLayer, RewardManager, EffectCollectItemsBuilder, ItemReward, RewardItem). [x] Event01 (tích luỹ nạp), [x] Event22 (đập hộp), [x] Event15 (đập heo; thanh toán chờ Shop GĐ3), [x] Event23 (nhiệm vụ hằng ngày), [x] Event24 (pass), [x] Event25 (nạp liên tiếp), [x] Event27/32 (bong bóng, 3 theme), [x] Event28 (tàu hoả; texture `_ccs` sinh ra trong `event28_textures.gd`), [x] Event30, [x] Event31 (xây cầu), [x] Event33 (vòng quay quà x hệ số), [x] Event35 (tháp kho báu rừng; móc vào phòng qua `RoomScene.addEvent35Icon` / `_collectEvent35Tokens` nếu phòng có), [x] Prophecy (xin xăm, 3 theme basic / bánh may mắn / aladdin), icon Streak / LuckyStar. Không làm: 02, 13, 14, 34 (không dùng nữa). Event16 thuộc session freemode. Còn: shop / inventory / mua token (GĐ3).

### Giai đoạn 6 — Platform & phát hành (3–4 tuần, bắt đầu song song từ GĐ3)
- [ ] SDK login (FB/Google/Apple/Zing), tracking, FCM, deeplink
- [ ] Hot update: tải PCK cho asset/config. Kiểm tra chính sách iOS với GDScript trong PCK
- [ ] Build theo market (20 market), checklist `ReleaseChecklist.md`, `ChecklistNewMarket.md`
- [ ] Soft launch 1 market (đề xuất **vn**), chạy song song với bản Cocos, rồi mở rộng

### Giai đoạn 7 — Improve art bằng AI image gen (sau khi gameplay ổn định)
- [ ] Texture 2×/3×: AI upscale/redraw theo từng sprite sheet, giữ đúng kích thước khung, pivot, silhouette để không lệch layout/hitbox
- [ ] Frame animation cá: xử lý cả chuỗi frame cùng tham số để không bị nháy giữa các frame
- [ ] Spine: upscale texture atlas, giữ nguyên toạ độ region (scale atlas, không đổi skeleton)
- [ ] Post-FX bằng shader (không cần art): glow 2D, nước/caustics nền, bloom khi trúng, screen shake, hit-stop, particle GPU
- [ ] Polish tween/transition popup
- [ ] Checklist so sánh trước/sau theo từng màn, user duyệt từng nhóm asset

### Chiến lược ra mắt: phát hành sớm theo "nội dung đang chạy"
Game có rất nhiều event và mini-game, nhưng **tại một thời điểm server chỉ bật một số ít**. Event đã tắt thì người chơi bản Cocos cũng không thấy.

→ Không cần port đủ 100% code mới ra được bản Godot. Chỉ cần port **core + mọi thứ server đang bật** là người chơi thấy nội dung **y hệt** bản Cocos. Event cũ port dần trước khi server bật lại.

| Phương án | Điều kiện ra bản Godot | Ưu | Nhược |
|---|---|---|---|
| **A. Ra sớm — ĐÃ CHỌN** | Xong GĐ0–4 + GĐ6 + các event/mini-game **đang live** của GĐ5 | Ra nhanh hơn nhiều, giảm lượng update Cocos phải port đuổi | Phải theo dõi lịch event, port event cũ trước khi server bật lại |
| B. Ra đủ | Port 100% mọi module | Không phải theo dõi lịch event | Lâu hơn đáng kể, trong lúc đó bản Cocos tiếp tục update |

Với A: cần danh sách event/mini-game đang bật và lịch bật sắp tới (lấy từ config server hoặc packet `SYSTEM_GAME_FUNCS` / `UPCOMING_EVENT_RESPONSE`).

---

## 5. Kiểm chứng "nội dung giữ nguyên"

1. **Packet parity**: chạy 2 client cùng account, log packet gửi/nhận (id + payload), diff tự động theo kịch bản (login, vào phòng, bắn 100 phát, mua item...).
2. **Visual parity**: chụp mỗi màn hình/popup ở Cocos và Godot cùng độ phân giải, đặt cạnh nhau. Checklist theo từng module.
3. **Tất định gameplay**: unit test orbit, va chạm, công thức reward chạy cùng input ở JS (node) và GDScript.
4. **Text parity**: script quét để đảm bảo mọi key localization bản gốc dùng đều có trong Godot.

---

## 6. Đồng bộ với bản Cocos đang tiếp tục update

- Mỗi module ghi lại **commit gốc lúc port** (`ported_from: <hash>`) trong `plans/port_status.md`.
- Hàng tuần chạy `git log <hash>..HEAD -- <thư mục module>` để biết module đã port nào có thay đổi, rồi port bổ sung.
- Asset/csd/lang chạy lại pipeline tự động. Chỉ logic JS là cần port tay.
- Thứ tự port theo **churn thấp → cao** (room/core trước, mini-game/event/card-collection sau) để giảm việc phải port lại.
- Đề xuất: khi bắt đầu GĐ5, team Cocos **báo trước** feature lớn để làm thẳng trên Godot nếu kịp.

---

## 7. Rủi ro

| Rủi ro | Mức | Giảm thiểu |
|---|---|---|
| Spine 3.7 → 4.2 lỗi hiển thị (mesh, path, IK) | Trung bình | Tool convert đã từng chạy được. Vẫn test sớm ở GĐ0 trên các file khó. Không có tech art nên con nào lỗi phải sửa bằng script/tool |
| Không có tech art | Trung bình | Mọi xử lý asset phải tự động hoá bằng script. Improve art dùng AI image gen + duyệt bằng mắt |
| Orbit/va chạm lệch so với server | Cao | Test tất định ở GĐ0, port nguyên văn `Physic.js` / `OrbitTransform`, không "tối ưu" công thức |
| Web export: spine trên web, threads/SharedArrayBuffer | Thấp | Web chỉ để test, chỉ cần mở chơi được. Build single-thread nếu cần |
| Hot update trên iOS (GDScript trong PCK) | Trung bình | Hot update chỉ asset/config trên iOS nếu cần. Xác nhận với team phát hành |
| SDK native (Zing login, payment, tracking) chưa có plugin Godot | Trung bình | Viết Android/iOS plugin wrapper, bắt đầu song song từ GĐ3 |
| Khối lượng event/mini-game tăng liên tục | Cao | Thứ tự theo churn, sync hàng tuần, soft launch sớm với tập nội dung live |
| csd2tscn chưa hỗ trợ đủ widget/timeline | Trung bình | Liệt kê ở GĐ0, mở rộng tool trước khi convert hàng loạt |

---

## 8. Đã chốt

| # | Câu hỏi | Trả lời (2026-10-20) |
|---|---|---|
| 1 | Nhân sự | 1 người + Claude Code, không tech art. Improve art dùng AI image gen |
| 2 | Convert spine | Không có license Spine. Dùng `spine_convert_3to4.py` từ Bingo, đã copy vào `tools/convertSpine/` |
| 3 | Web | Chỉ để test, chưa có yêu cầu cụ thể |
| 4 | Chiến lược ra mắt | **A — ra sớm theo nội dung đang chạy** |
| 5 | Server dev | Có. Host/port lấy từ `server_config.json` của bản JS (mục 2.4) |

## 9. Câu hỏi còn mở

1. Account test cho dev/sandbox và cách lấy session login khi chạy từ Godot editor (không ghi vào file plan).
2. Danh sách event/mini-game đang bật + lịch sắp tới (phục vụ phương án A). Có thể lấy từ packet server khi login dev.
