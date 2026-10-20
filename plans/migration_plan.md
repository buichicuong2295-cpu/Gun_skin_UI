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
- [~] Common UI: xong BaseNode/BaseScreen, ScrollList, CustomRichText, HtmlText, UIUtils, ActionGame, TextUtils (fitTextWidth / adjustFontSizeWithArea) (xem mục Core). Còn: NotificationLayer
- [~] Debug: `DebugOverlay` (F3: FPS, frame time avg/max, draw calls, node, RAM — chỉ debug build), packet log (`"PacketLog": true` trong config_env.json → user://packets.log, dạng `ms in|out id name hex`). Còn: cheat panel (`game/cheat`)
- [ ] Script build Android/iOS/Web (web = bản test)

**Chạy game (2026-10-20):** main scene = `scenes/main.tscn` (Main đăng ký handler + screen, mở LOGIN). Luồng đã chạy với sandbox: LoginScene → IDLoginLayer → requestAfterLogin → LobbyLayer (layout `_ccs.MenuLayer`, tên/ID/level/vàng) → Play → phòng (Room POC làm screen ROOM_NORMAL) → Esc/Back rời phòng → Lobby. Test tự động: `tests/scene/flow_login_lobby_room.gd`. Room POC chạy riêng: mở `scenes/poc/poc_main.tscn`.
- Layout `_ccs.*` không có JSON export trong repo → convert từ csd (`scenes/ccs/game/...`, hằng `Ccs.X`); ~118 class lệch nhẹ so với `src/game/_ccs/*.js` sinh tự động → kiểm khi port từng màn.
- Text có `UserData` localize/Empty/UpperCase (quy tắc ccs-parser) → converter đánh dấu, `BaseNode` dịch lúc nạp.
- Node preview của designer (FrameEvent chứa "Fake", tên chứa "fake", ảnh trong `/_fake/` — quy tắc tools/csdreader) bị converter bỏ, giống `_ccs` JS (vd `_fake` nền Halloween che nền lobby).

### Giai đoạn 2 — Core loop (6–8 tuần) · **Milestone M1: chơi được**
- [ ] Loading / update-asset / login / authen
- [~] Lobby, menu, chọn phòng, freemode, bot-freemode
  - [x] Map saga (2026-10-20): `scripts/map_saga/` (MapSagaModule, MapSagaBase + 5 map, MapSagaUtils, MapSagaNetworkHandler 1047/1048/1049), `MapSagaButton` + `MapSagaQuestIcon`; LobbyLayer có carousel (kéo / chạm xoay, Play vào map đang chọn), nền + mascot spine + mark theo map (`_initBgr`, `updateBackground`). Join VIP/aquarium/dragon (`CmdSendJoinRoom` 1043), mọi ROOM_* screen tạm mở Room POC. CONSTANTS chuyển về LobbyModule (đọc đủ gói: TRIAL_MAP_ID, PEGASUS_*, ...). MemberShip tối thiểu (MEMBER_SHIP_INFO → isActive).
  - [x] MapSagaInfoPopup (2026-10-20): điều kiện mở (MapSagaQuestMilestone, mở nhanh bằng gem → 1048), cá của map (FishCell + FishConfigManager từ `fish_config.json`, lọc theo map), next/prev; ScrollList trong ScrollContainer cũ (SHOW_NEVER + SIZE_EXPAND_FILL). Hằng FishCellConfig sinh bằng `gen_fish_lib_constants.js`.
  - [x] HtmlText (2026-10-20): `scripts/common/html_text.gd` (RichTextLabel push API: font color/size/outline/shadow/style, img, br, strike); converter đánh dấu FrameEvent="HtmlText" → BaseNode thay. Lobby ID/Lv dùng markup như JS.
  - [x] MapSagaPopup (bản đồ tổng, hiệu ứng mở giấy lần đầu, ScrollList), MapSagaUnlockPopup (chuỗi popup sau MAP_SAGA_INFO), MapSagaLockPopup (2026-10-20). Test offline: `tests/scene/test_map_saga.gd`.
  - [ ] Glow trial (EffectGlowRect), Pegasus, notify progress, panel kỷ lục Long Cung, popup hội viên, FishInfoLayer; nút mở MapSagaPopup (LobbyVipBtn / PopupMenu chưa port)
  - [ ] Phần còn lại của menu: avatar, sự kiện, offer, nút dưới, red dot, HtmlText ID/Lv
- [~] Room (2026-10-20): `scripts/room/ui/RoomScene.gd` thay Room POC cho mọi ROOM_* screen — layout RmScreen, Background (ảnh, chưa bọt), 4 ghế `GuiUserInRoom` (vào/ra ghế, súng + đổi súng, xoay theo chạm, giật + lửa nòng, head point, vàng/level/sức súng, xoay bàn 180° cho ghế trên), bắn theo attackSpeed, đạn người khác, cá theo orbit, va chạm → FIRE, cá chết + vàng, thoát có xác nhận; danh sách súng (GunItem: khoá theo vàng/zone/level, đổi súng), hiệu ứng bắt cá (bong bóng + bay về súng), nhãn +vàng (BMFont reward_coin) / +exp (TextWithIcon), toast; hình cá theo skin mặc định: `tools/pipeline/gen_fish_visual.js` CHẠY các class cá JS trong sandbox (stub ghi lại lệnh) → `fish_visual.json` (spine atlas + transform/anim, hoặc danh sách frame + fps) cho 69/70 loại; Fish.gd dựng spine / frame anim từ đó (cache skeleton data). Chưa: Megalot (hình tĩnh); FestivalFish dùng theme mặc định (summer), chưa theo EVENT16_THEME. Bảng thưởng boss (2026-10-20): `tools/pipeline/cc_sandbox.js` (mini-Cocos ghi lại cây node) + `gen_board_layout.js` → `board_layout.json` (32 bảng); `ShareBoard.gd` dựng bảng bất kỳ từ đó (tên, thưởng, avatar, hiện/bay về súng/ẩn); `ShareBoardUtils` chọn bảng theo cá. Avatar (`scripts/system/avatar.gd`, tròn/vuông, ảnh URL + cache đĩa) ở lobby, ghế, bảng. Kỹ năng boss (2026-10-20, dở dang): gói INGAME_SKILL → kỹ năng trên ghế (SkillIngame, icon đếm ngược tròn), Phượng Hoàng bắn miễn phí, đạn Cá Hổ xuyên cá + gửi INGAME_SKILL_PIRANHA, đạn Lươn Điện lan + gửi INGAME_SKILL_SHOCKWAVE, đạn Pegasus + tốc độ bắn, bảng vàng buff (cộng dồn, hết buff bay về súng); lưới nổ khi trúng, cá nháy đỏ, tiếng trúng. Sheet chữ: chỉ nạp text-*-vn (trước đó -en ghi đè). Hiệu ứng "ăn" boss (2026-10-20): `scripts/room/ui/effect/` (EffectEatPhoenix + rung nền, EffectEatAura = cáo/cá hổ, EffectEatElectricEel, EffectEatPegasus dùng layout PegasusSkillEffect_N + particle mũi tên), catchFish theo đủ nhánh JS (GA/FOX/PIRANHA/EEL/PEGASUS/DRAGON/5 rồng + âm thanh), aura trên ghế (vòng lửa phượng hoàng, aura súng + lửa particle của cáo, cá hổ, lươn, pegasus), cá Cáo có aura particle + 3 lửa, Fox/Dragon.dead (ánh sáng + linh hồn), Fish.disappear; bảng vàng Pegasus (đếm tăng như runActionsPlus) + đồng hồ 00:0s khi buff còn ≤ 7 s. Test offline `tests/scene/test_room_skills.gd`. Lưới: cáo 3 lưới (đạn có đuôi cáo `createFoxTrail`), cá hổ, lưới điện ElecHit + rung nền. CÒN: lưới lion / lưới particle sự kiện, cacheShareBoardHordeId (bảng rồng), gửi BoardInfo pegasus (onHideBuffGoldBoard). Chưa: Dragon5Board, FestivalFishBoard, bảng rồng theo boardType, share/coin burst, HUD avatar, skill/buff/aura, danh sách súng, super mode, cánh, skin súng, jackpot, chat, offer/icon tính năng, auto fire, khoá mục tiêu, freeze, tutorial, bot, popup kết quả.
  - Vật phẩm trong phòng (2026-10-20): module Item lõi (`ItemConstants` sinh bằng `gen_item_constants.js`, `ItemData`, `ItemConfigData`, `ItemsManager`), kho đồ từ INVENTORY_LIST + thời gian/cooldown từ ITEM_CONSTANT_INFO (gửi sau login). Thanh vật phẩm `GuiSkillItemList` / `ButtonItemSkill` / `ItemSkill` (4/hàng, kéo ẩn/hiện, chạm = dùng, giữ 0.5 s = tự dùng, vòng đang dùng/cooldown, hết thì bỏ trừ 4 món luôn hiện), INGAME_USE_ITEM gửi/nhận, `ItemFreemode` (bắt đầu/kết thúc từng món), đóng băng (dừng đồng hồ cá, lớp băng, emo đóng băng/rã băng + tường lửa particle), x2 exp / chống bom (icon đếm ngược trên ghế), tăng tốc (đạn đôi, tốn x2), buff vàng (vòng sét trên ghế). Test offline `tests/scene/test_room_items.gd`, sandbox: dùng x2 exp thật. Hồng tâm (2026-10-20): khoá cá theo danh sách ưu tiên FishManager.listPri, chạm chọn cá / bỏ khoá, đạn chỉ trúng cá bị khoá (collision3Circle), lưới mở ở vòng tròn ngắm, đường chấm TargetLine, ngắm trước 0.5 s (getPosAutoFire2), người khác bắn kèm hordeId cũng hiện khoá; luồng chạm/tự bắn viết lại theo JS (TOUCH_MOVE / AUTO_AIM, autoFire). Bom (2026-10-20): OPEN_BOMB / BOMB_EXPLODE, EffectBomb (ngắm trên ghế, ném tới điểm ngẫu nhiên, dấu mục tiêu, vòng nổ, x5 = 5 quả + rung), bảng BombBoard / SuperBombBoard, cá chết lần lượt bay về súng. CÒN: cá chống bom (khiên, EffectAntiBombLayer), triệu hồi boss, tự bắn, mua nhanh (medal shop), tip tự dùng, số lượng/lần ở super mode, GuiBuffItemList.
  - Lên cấp (2026-10-20): INGAME_LEVEL_UP → huy hiệu GuiLevelUp gần ghế, level trên ghế. CÒN: UnlockGunPopup (mở khoá súng), checkUnlockFeature.
  - Trang bị (2026-10-20): INGAME_EQUIMENTS → cánh (54 loại, `gen_wings.js` chạy Wings.create/WingEffectShow trong cc_sandbox, nay ghi cả **cc action**; phía Godot `CCNodeTree` dựng cây node + `CCAction` phát lại action bằng Tween — dùng lại được cho hiệu ứng dựng bằng code), đuôi đạn VIP (cầu vồng = `CCMotionStreak` port cc.MotionStreak, 50 loại đuôi frame từ `gen_trails.js`). Test `tests/scene/test_wings.gd`. Skin súng (105 loại spine, `gen_gun_skins.js` theo ghế × super mode → `GunSkin`: idle / shoot nhanh theo tốc bắn, mix animation, xoay vòng anim bắn). Test `tests/scene/test_gun_skins.gd`. HUD (viền avatar + đế súng theo item), gem (3 ô + dời nhãn level). CÒN: HUD spine (VIP vàng/bạch kim/kim cương), khiên (DailyModule), đuôi EVENT_SUN (particle), cánh khi super mode.
  - Super mode (2026-10-20): SUPER_MODE_INFO / INGAME_SUPER_MODE_CHANGE, nút chế độ trên bảng súng (`SuperModeItem`), sức súng x giá trị mode, vòng x5/x25 trên avatar + aura súng, đạn có glow power-up, hiệu ứng "Bản năng vô cực", số vật phẩm/lần theo cấu hình super mode, kiểm tra vàng tối thiểu (đổi súng rẻ hơn + thông báo). Sandbox: modes [1, 100, -10000]. CÒN: popup xác nhận khi vật phẩm đang chạy, tutorial super mode (btnInfo), skin súng/cánh theo mode.
  - Jackpot (2026-10-20): `JackpotInfo` (+ JACKPOT_INFO, setInterval/skin khi vào phòng, id + giờ xuất hiện từ gói horde, đóng băng dời giờ), `JackpotCrab` (cua vàng phòng thường: lốc xoáy, nhảy vào, đi qua lại, bảng thưởng nhấp nháy + đếm tăng, trúng đạn nảy + rơi xu, bị bắt vào bong bóng bay về người thắng, hết giờ thì lốc cuốn đi), va chạm đạn + FIRE, bảng JackpotBoard, vàng. CÒN: skin rồng/rùa/lân (spine), khoá mục tiêu jackpot, khiên chống bom, ItemCollecter (accGold).
  - Hết vàng (2026-10-20): chạm/tự bắn không đủ vàng → huỷ super mode, hoặc đổi súng lớn nhất đủ vàng (getGunIdEnoughCurrGold), hoặc popup hết vàng; sau mỗi phát nếu thiếu thì đổi súng; OPEN_FIRE gửi sức súng gốc (không nhân mode). CÒN: PopupRuleManager.popupBankrupt (offer / hỗ trợ vàng / shop).
  - Thanh tích luỹ ItemCollecter (2026-10-20): INGAME_ACCUMULATION → FreemodeData (scripts/room/logic/freemode_data.gd, MilestoneData) + scripts/room/ui/item/item_collecter.gd; JACKPOT_INFO accGold/isAccReset đẩy mốc; cá chờ ≥75 %, ăn ở 100 % (collectItem); ẩn khi mở list súng; nút vòng quay = hỏi rời phòng. CÒN: toast notifyItemCollected, Wheel sau khi rời, mốc event (EVT02/EVT07).
  - Skin cá theo theme phòng (2026-10-20): INGAME_FISH_THEME → RoomModule._fishSkins (fishType → skin item, ItemConfigData có fishType/spine/isSkinDefault); gen_fish_visual.js chụp thêm `skins` cho mỗi loại (36 skin khác mặc định, ItemUtils.getFishSkinAtlasFile từ items_config); Fish._initSprite dùng visual của skin (frame từ nhiều sheet → ResMgr.getFrame, spine đổi khi atlas khác); rời phòng xoá skin. Test tests/scene/test_fish_skins.gd. CÒN: kích thước va chạm theo sprite của skin, skin BACKGROUND, MEGALOT chưa chụp được.
  - Gói server gửi trong phòng mà client chưa xử lý (đo bằng `Net.unhandled`, in ở cuối `flow_login_lobby_room.gd`): MEGALOTT_START / MEGALOTT_BOSS_INFO.
- [ ] Room đầy đủ: mọi loại cá (FishType, spine fish, festival, piranha, thunder cat, lion, eel, pegasus, turtle-wheel, megalot boss...), gun + gun-skin, bullet/laser/trail/net, skill, item buff, super mode, wings, board, user-in-room, chat/emo
- [ ] Reward/coin fly/jackpot/broadcast, effect chung
- [ ] Tutorial / tutorial_new, unlockFeature
- [ ] Fish-lib

**M1**: một user mới có thể login → lobby → vào phòng chơi đầy đủ như bản Cocos.

### Giai đoạn 3 — Kinh tế & profile (4–6 tuần)
- [ ] Shop, payment (IAP Google/Apple + kênh web), offer/offer-coupon/popup queue, gift-voucher
- [ ] Inventory, item, profile, avatar, VIP, member-ship, mail, daily, quest, streak, channelMission
- [ ] Medal-shop, gun-skin exchange, replaceItems, blind-box, reward-item

### Giai đoạn 4 — Social (3–4 tuần)
- [ ] Friend, inviteFriend, ranking, guild (client network riêng), shareimage

### Giai đoạn 5 — Nội dung lớn (chạy nhiều agent Claude Code song song, mỗi agent một module)
- [ ] Endless-boss
- [ ] Map-saga, prophecy, wheel, luckyStar, pickLuck, slot-machine, survey
- [ ] Card-collection
- [ ] Mini-game
- [ ] Event: **ưu tiên event đang live và lên lịch gần**, event đã tắt port sau hoặc bỏ nếu server không còn bật
  - Session "event" (2026-10-20/21, `scripts/event/`, `scripts/reward/`; test offline `tests/scene/test_event22/28/30/31.gd`, live `live_event30.gd` user 77): khung event (RootEventData/Manager, EventRankingData, grand prize, milestone popup, ranking rows, tutorial, menu lobby + danh sách event đang bật), reward (ItemCell, ClaimItemLayer, InboxRewardLayer, RewardManager, EffectCollectItemsBuilder, ItemReward). [x] Event01 (tích luỹ nạp), [x] Event22 (đập hộp), [x] Event28 (tàu hoả; texture `_ccs` sinh ra trong `event28_textures.gd`), [x] Event30, [x] Event31 (xây cầu). Chưa: 14, 16 (freemode), 25, 27, 33, 34, 35; shop / inventory / mua token (GĐ3).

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
