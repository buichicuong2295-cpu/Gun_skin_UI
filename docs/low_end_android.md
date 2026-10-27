# Hỗ trợ máy Android yếu — việc cần làm

Đánh giá ngày 2026-10-25. Số đo trên PC (Core Ultra 5 235U, Intel Xe, OpenGL 3.3, 640x1136), số cho Android là ước tính.
Đo lại: `godot --path . --resolution 640x1136 res://tests/runner.tscn -- res://tests/scene/test_hw_budget.gd`
(`HW_OVERDRAW=1` ước lượng overdraw, `HW_TEXDUMP=1` liệt kê texture đang giữ, `HW_SCENARIOS=` chọn màn hình).

## Hiện trạng

- Cấu hình tối thiểu hiện tại: Android 9+, arm64, GPU Adreno 618 / Mali-G57, **4 GB RAM** (6 GB cho chắc), chip tầm
  Snapdragon 680/695, Helio G88/G99 → room đông cá khoảng 30–45 fps.
- Khuyến nghị (room 60 fps): Android 11+, Adreno 642L / Mali-G68 (Snapdragon 778G, Dimensity 900), 6 GB RAM.
- Máy 3 GB, Mali-G52 / Adreno 610: chưa chạy được ổn cho tới khi làm xong mục 1 và 3 bên dưới.

| Màn hình | Frame ms (avg / p95) | Draw call | Texture MB | Overdraw |
|---|---|---|---|---|
| Lobby idle | 3.6–3.9 / 5.9 | 147 | 938 | 2.9x |
| Popup lobby (túi đồ, quest, mail…) | 4–6 / 6–8.7 | 153–248 | 939–965 | 3.7–7.1x |
| Room 60 cá, 4 súng bắn | 10.3–12.8 / 12–22 | 780–920 | 1038 | 4.6x |
| Gacha rồng | 6.4 / 8.3 | 226–264 | 1167–1190 | — |
| Event30 popup | 7.4–7.9 / 10–11 | 567–904 | 878–1121 | 11.5–14.2x |
| Bầu Cua | 2.8 / 4.2 | 87–105 | 969–1141 | — |

## Việc cần làm (theo thứ tự hiệu quả)

1. **Nén texture (quan trọng nhất).** 835 ảnh đang import `compress/mode=0` (lossless) → RGBA8, ~1 GB texture ở lobby / room,
   tổng app ~1.8–2 GB (máy 3 GB bị tắt app). Chuyển atlas sang VRAM Compressed (`compress/mode=2`, ETC2 / ASTC — project đã
   bật `import_etc2_astc`): ~4 lần nhỏ hơn (1.04 GB → ~260 MB), APK nhỏ theo. Soát các sheet có chữ / UI xem có nhoè
   (client_master `docs/astc-sprite-sheet-evaluation.md` gợi ý ASTC 5x5 / 6x6 cho sheet hình lớn).
   **Đã làm (nhánh low-ram-android, 2026-10-26):** 822 ảnh (trừ icon app) → `compress/mode=2`, `high_quality=true`
   (Android ASTC 4x4, PC BPTC; Godot import không chọn được block 5x5 / 6x6). Ảnh lẻ kích thước được đệm tới bội số 4,
   không co giãn (vùng AtlasTexture không lệch); sai số trung bình 0.2/255 (ETC2 ~1.9/255). PC (`test_hw_budget`):
   texture lobby 938 → 242 MB, room 1038 → 275 MB, frame time như cũ. Galaxy A10 (1.7 GB RAM, Android 9 32-bit): trước bị
   tắt app ở màn login (PSS 935 MB, GL 480 MB), sau vào room hướng dẫn 55 fps, PSS ~470 MB. APK 512 → 520 MB (ASTC nén zip
   632 → 277 MB). Lần import đầu trong một bản clone / worktree mới: chạy `--import` hai lần (lần đầu extension Spine chưa
   đăng ký nên .atlas / .spine-json không import → spine null).
2. **Tải sheet theo tính năng.** `res_firstload` giữ sẵn ~580 MB sheet (guild-1/2, reborn-0, map-saga, endless-boss2,
   container…) mà lobby chưa cần (JS tải nhóm này ở RGBA4444, nửa bộ nhớ). Tải khi mở tính năng, giải phóng khi đóng
   (`unloadUnusedResource`). Cân nhắc nửa độ phân giải cho nền lớn ở máy yếu.
3. **Giảm draw call trong room xuống < 400** (đang 780–920). Renderer compatibility chỉ gộp các item liền nhau cùng texture
   và material: gom bóng cá vào lớp riêng dưới tất cả cá, tắt material riêng của cá (outline, shader) khi không dùng, gộp
   ảnh cá nhỏ / đạn / lưới vào chung atlas.
   **Nguyên nhân chính (2026-10-26):** spine-godot tạo một `SpineMesh2D` cho mỗi slot và renderer vẽ mỗi canvas mesh một
   draw call → cá spine 7–8 draw call (room PC: 553 draw call, ẩn spine còn 92). Đã sửa spine-godot
   (`tools/spine/spine_godot_4.2_batch_slots.patch`, nhánh low-ram-android): gộp các slot liền nhau cùng texture + material
   vào mesh của slot đầu (màu theo từng đỉnh), mesh chỉ vẽ lại khi có / vừa mất tam giác, 4 signal mỗi frame chỉ phát khi
   có người nghe. A10 room đông cá: 450–600 → 175–195 draw call, 37–44 → 22–23 ms. Có trong `bin/android/*.{arm32,arm64}.so`
   (2026-10-27); iOS / Windows vẫn là bản spine chính thức (cần Mac / MSVC).
4. **Giảm script trong room** (7–8.7 ms / frame trên PC, hơn nửa là tween + xử lý trễ: 68 tween, 60 `Fish._process`): bớt
   tween / timer riêng từng con cá, gom di chuyển cá vào một vòng lặp quản lý; giữ `Fish.cullOffscreen` và
   `halfRateSmallSpines`, cân nhắc nửa tần suất cho cá vừa ở máy yếu.
   **Đã thử, bỏ:** spine nửa tần suất cho mọi cá thường ở máy yếu (`GC.isLowEndDevice()`: Android 32-bit hoặc RAM < 3.5 GB,
   giữ lại để dùng sau): PC 3.31 → 3.16 ms, A10 không đo được khác biệt (room đông vẫn 23–27 ms). Di chuyển cá đã gom trong
   `RoomScene._process`. Còn lại trên A10 là GDScript (chậm hơn JS JIT của bản Cocos nhiều lần): bước tiếp theo nếu cần là
   đưa di chuyển / va chạm / updateView sang GDExtension C++.
5. **Overdraw Event30** (11–14 lớp, 7–8 lớp toàn màn hình): ẩn lobby / room phía dưới khi popup toàn màn hình mở, không chồng
   nhiều lớp làm tối, cắt bớt vùng trong suốt của sprite lớn.
6. **Giật lần đầu mở** (140–509 ms trên PC, ~1–3 s máy yếu: room pool, gacha rồng, Endless Boss, Event16/30): tải trước theo
   thread sau màn hình loading; làm nóng shader / blend mode một lần lúc tải (`shader_baker` đang tắt).
7. **Render độ phân giải thấp cho máy yếu:** `stretch/mode="viewport"` (vẽ 640x1136 rồi phóng to) giảm fill ~3.6 lần trên
   máy 1080p, đổi lại hình kém sắc nét.
8. **APK 340–400 MB** > giới hạn 150 MB của Google Play: chuyển sang AAB + asset pack (mục 1 cũng giúp giảm dung lượng).
9. Cấu hình export: `min_sdk` / `target_sdk` đang để trống (mặc định API 24) — đặt rõ theo cấu hình tối thiểu chọn.
10. ABI 32-bit (đã làm 2026-10-26): Galaxy A10 và nhiều máy rẻ chip 64-bit nhưng chạy Android 32-bit, APK chỉ có arm64 báo
    `INSTALL_FAILED_NO_MATCHING_ABIS`. APK giờ có `armeabi-v7a` + `arm64-v8a` (export_presets.cfg, `app_abi` trong
    .build/*/android/config.json). Spine không phát hành bản arm32: `bin/android/*.arm32.so` tự build từ spine-runtimes
    nhánh 4.2 + godot-cpp 4.5, NDK 28.1 (`scons platform=android arch=arm32 target=template_debug|template_release`).
    Phải áp `tools/spine/godot_cpp_4.5_arm32_alignas.patch` vào godot-cpp trước (backport từ godot-cpp master): không có
    nó thì các kiểu builtin (RID…) là `uint8_t opaque[]` căn lề 1 byte, Godot đọc RID ở địa chỉ lẻ bằng `ldrd` → SIGBUS
    BUS_ADRALN khi vào room trên ARM 32-bit (arm64 chịu được đọc lệch nên không lỗi).
    Engine: image zunner trên CI (Godot 4.6.2 ZPS) chưa có `libgodot_android.so` armeabi-v7a → APK từ CI vẫn crash trên
    máy 32-bit (UnsatisfiedLinkError) tới khi image có engine 32-bit; export bằng template chính thức 4.7.2 thì chạy.

## Trạng thái trên Galaxy A10 (2026-10-27, đã merge vào main)

Máy đo: Samsung Galaxy A10 (SM-A105G, Exynos 7884, Mali-G71 MP2, 1.7 GB RAM, Android 9 chỉ chạy app 32-bit). Đo bằng
bản **release** (bản debug chậm hơn nhiều), room server live, người chơi tự bắn. Khoảng 10% máy Android đang cài game là
32-bit (Play Console, 2026-10-27: 58 nghìn trên ~584 nghìn).

### Tóm tắt

| | Trước (2026-10-25) | Sau (2026-10-27) |
|---|---|---|
| Mở game | bị tắt app ở màn login (PSS 935 MB) | chạy, PSS ~470 MB |
| Draw call room đông | 450–600 | ~200 |
| Room đông (Long Cung, 4 người bắn) | 37–44 ms (23–27 fps) | 17–22 ms (45–58 fps) |
| Room nặng (~30 spine, ~1500 node) | 40–60 ms | 22–28 ms (36–45 fps) |
| Đạn mặt trời / nổ thưởng lớn (700–970 hạt particle) | +5–7 ms mỗi frame | +0.5–0.7 ms |
| Boss sứa xuất hiện | khựng 146 ms, nodes 22–24 ms | khựng 40 ms, nodes 13–17 ms |

Chưa giữ được 60 fps (cần cả frame < 16.7 ms). Mục tiêu thực tế cho A10: 45–50 fps ổn định (20–22 ms).

### Đã làm và hiệu quả

| Việc | File | Hiệu quả (A10) |
|---|---|---|
| Texture VRAM compressed (ASTC 4x4 Android, BPTC PC), 822 ảnh | `*.png.import` | texture lobby 938 → 242 MB; A10 hết bị tắt app |
| APK có `armeabi-v7a` + `arm64-v8a`; spine arm32 tự build, vá căn lề godot-cpp (SIGBUS) | `export_presets.cfg`, `bin/android/*.arm32.so` | cài và chạy được trên máy 32-bit |
| Spine: gộp các slot liền nhau cùng texture + material vào một mesh; 4 signal mỗi frame chỉ phát khi có người nghe | `SpineSprite.cpp` | room 450–600 → 175–195 draw call, 37–44 → 22–23 ms |
| Spine: bỏ `sort_slot_nodes` khi không cần; gom mesh vào vector C++, chép một lần mỗi mesh | `SpineSprite.cpp` | sort 0.6–0.76 → 0.01 ms; ~8 → ~5 µs mỗi slot |
| Spine: mesh không đổi số đỉnh / texture thì cập nhật buffer tại chỗ (không `queue_redraw` + clear + `add_mesh` mỗi frame) | `SpineSprite.cpp` (`update_in_place`) | A/B: `after` 3.3 → 1.7 ms, frame −0.3 ms |
| Spine: slot thường và slot cộng sáng (material mặc định) chung một shader premultiplied alpha (vertex cộng sáng có u + 2) | `SpineSprite.cpp` (`ICA_MERGED_SHADER`), `tests/scene/test_spine_merged_blend.gd` | A/B: draw call spine 63 → 31, cả frame 228 → 198, frame −0.8 ms |
| Particle Cocos: thuộc tính theo `Packed*Array`, vẽ bằng một `MultiMesh`; phần tính hạt trong C++ (`CCParticleCore`) | `cc_particle_system.gd`, `CCParticleCore.cpp` | 969 hạt 6.8 → ~0.7 ms |
| Vệt đạn mặt trời bằng `CPUParticles2D`; vệt cầu vồng vẽ cả dải một lần | `bullet.gd`, `cc_motion_streak.gd` | PC 12 vệt 0.51 → 0.03 ms; hết mất đoạn vệt |
| Vầng sáng đạn super mode `z_index -1` (mọi vầng sáng vẽ trước mọi viên đạn; trước: 2 draw call mỗi viên) | `bullet.gd` (`powerUp`) | bớt ~1 draw call mỗi viên đạn super; chưa đo riêng |
| Avatar tròn: cắt hình bằng shader `circle_clip.gdshader` trên từng ảnh thay cho `clip_children` (trên GLES3 một item `clip_children` là canvas group, chép back buffer mỗi frame) | `scripts/system/avatar.gd`, `shaders/circle_clip.gdshader` | ~1.2 ms mỗi frame cho avatar 4 ghế trong room; boss sứa hiện nhiều avatar tròn càng lợi |
| Broadcast: 3 widget dựng sẵn và vẽ chữ một lần (ẩn, alpha 1/255) khi thêm layer, glyph / viền chữ vào cache font trước | `BroadcastLayer.gd` (`_prewarm`), `BroadcastWidget.gd`, `tests/scene/test_broadcast_perf.gd` | thanh broadcast hiện lần đầu: PC 5–14 ms + một frame 21 ms (A10 ~10 lần, mỗi tên mới một frame ~30 ms) → không còn khựng |
| Boss sứa: cache texture trong `ResMgr` (icon vàng của bộ đếm load lại mỗi frame), danh sách avatar chỉ parse khi đổi, avatar trong cache đĩa giải mã trên worker thread, tải trước CCS / spine Megalot | `res_mgr.gd`, `avatar_module.gd`, `async_sprite.gd`, `resource_manager.gd` | xem bảng tóm tắt (`tests/scene/test_megalot_perf.gd`) |
| `Fish._process` chỉ bật cho cá có việc mỗi frame | `fish.gd` (`_refreshProcess`) | `fishProc` 1.3–2.7 → 0.05–0.25 ms |
| Cache 1 s cho buff tốc độ bắn (mỗi phát bắn duyệt cả túi đồ) | `items_manager.gd`, `gun_skin.gd` | ~0.9 → ~0.17 ms mỗi phát |
| Va chạm đạn–cá loại sớm cặp ở xa | `RoomScene.checkCollision` | nhỏ |

Spine vá có trong `bin/android/libspine_godot.android.template_release.{arm32,arm64}.so`: spine-runtimes 4.2.120
(`e7dc143`) + `tools/spine/spine_godot_4.2_batch_slots.patch` (+ `godot_cpp_4.5_arm32_alignas.patch` cho arm32), NDK
28.1, `python -m SCons platform=android arch=arm32|arm64 target=template_release`. **Bản arm64 chưa chạy thử trên máy
thật.** Bản debug Android, iOS, Windows vẫn là spine chính thức: không có `CCParticleCore` / `get_profile`, game tự
chạy đường GDScript (đúng nhưng không nhanh hơn).

### Frame room còn lại (A10, 2026-10-27, ~30 spine)

Mọi phần chạy nối tiếp trên một luồng (`GLThread`), nên frame = tổng các phần.

| Phần | ms | Gồm |
|---|---|---|
| `nodes` (mọi `_process`) | 10–13.5 | spine ~6 (`apply` + `world` ~2–2.5, `meshes` ~3 gồm đẩy vertex buffer); cá 2.5 (va chạm 1.1–1.4, hiển thị 0.9); mạng 1.5; đạn / súng 1.2; ghế, vàng, particle ~1; chưa rõ ~1 |
| `draw` | 7–7.5 | ~200 draw call, ~20–35 µs mỗi cái + ~3 ms cố định |
| `after` | 1.7–2.5 | tween (~100–170 cái), lệnh deferred |
| `wait` | 2.5–3.2 | swap / vsync / GPU |
| **Tổng** | **22–28** | 36–45 fps |

Draw call theo `[FrameLog] batches` (sau khi gộp blend spine): spine ~31, chữ font mặc định 22–30, bảng freemode
trong `PanelContainer` cắt 21 (7 ô × khung / icon / chữ xen kẽ), đuôi cáo `fox-1` 11–16 (2 đuôi trên mỗi viên đạn),
ảnh UI các atlas (`item-1`, `hud`, `freemode`, `bubble`, `net`…) 25–35.

### Việc còn có thể làm (theo thứ tự nên làm, ước tính trên A10)

1. **Spine ngoài màn hình không tính** (không đổi hình): cá bơi vào từ ngoài màn hình nên luôn có vài con ở ngoài. Đo
   trước số spine ngoài màn hình, rồi bỏ `apply` / `world` / `meshes` của chúng (vẫn chạy `animation_state.update`,
   event dồn vào lần apply sau). Ước tính 0.5–1.5 ms.
2. **Gộp draw call UI:** bảng freemode (xếp cho khung / icon / chữ của 7 ô vẽ liền nhau, 21 → ~4), chữ xen giữa ảnh
   trong ghế / HUD, đuôi cáo (`z_index +1`: đuôi lên trên lưới, khác hình cũ, cần đồng ý). Ước tính bớt 60–80 draw
   call, 1.5–2.5 ms. Cẩn thận z trong dải HUD (`RoomScene.Z_*`), xem `[FrameLog] batches` trước / sau.
3. **Va chạm + hiển thị cá sang C++** (GDExtension như `CCParticleCore`): `fishClockHit` + `fishView` ~2–2.5 ms →
   ước tính bớt 1.5–2 ms. Việc vừa, phải giữ khớp logic server.
4. **Bớt tween khi bắn và khi bắt cá:** `GuiUserInRoom.runEffectFire` + `actionRotate` tạo 3–4 tween mỗi phát; chữ
   "+vàng" / exp 2–3 tween mỗi label → tính trong `_process` hoặc một vòng lặp chung. Ước tính 0.5–1 ms.
5. **Mạng ~1.5 ms:** đo phần đọc gói (`in_packet.gd`, `flat_buf.gd`) so với phần xử lý (`INGAME_OPEN_FIRE` ~1.2 ms mỗi
   gói, `INGAME_FIRE` 1–2 ms); label vàng 4 ghế (`updateGoldText` ~0.3 ms mỗi phát, shape font mỗi lần) → cập nhật tối
   đa ~10 lần / giây hoặc vẽ số từ bitmap font.
6. **Engine Godot arm32 tự build:** bản chính thức chia số nguyên bằng phần mềm (`__udivmodsi4` ~4% CPU trên A10).
   Build lại cho ARMv7 có lệnh chia phần cứng (`-mcpu=cortex-a53` / `armv7ve`) bớt ~1 ms; việc lớn (build engine +
   template), làm cùng lúc với việc thêm engine 32-bit cho image CI.
7. **Cá nhỏ ở xa nửa tần suất** (`SpineSprite.set_half_rate_min_slots` đã có, đang tắt): lợi ~1 ms nhưng chuyển động
   kém mượt; chỉ bật cho máy yếu nếu các mục trên chưa đủ.
8. **Spine vá cho iOS / Windows** (cần Mac / MSVC) để iOS cũng có particle C++ và gộp blend.
9. **Khựng lần đầu** (chuyển màn hình, cá lớn, hiệu ứng mới: 130–750 ms): tải trước, tạo sẵn node, làm nóng shader.
10. Lobby: ẩn lobby khi popup toàn màn hình mở (lobby nghẽn GPU); tải spritesheet theo tính năng (~580 MB tải sẵn,
    giảm RAM, không tăng fps).
11. Lỗi thấy khi đo: tài khoản 0 vàng bấm vào room thì màn hình tối, 15 fps, Shop không hiện (thiếu frame
    `e15_token.png`, 3 lần `SHOP_INFO`).

Ngoài code:
- Image zunner (CI) cần engine Godot 32-bit (`libgodot_android.so` armeabi-v7a), không thì APK từ CI crash trên máy
  32-bit; export local bằng template chính thức 4.7.2 thì chạy.
- Chạy thử bản arm64 (spine vá) trên một máy 64-bit: vào room, đạn mặt trời, cá phát sáng, không crash.

### Đã thử, không giữ

- Khoá room 30 fps cho máy yếu ("tiết kiệm pin"): người chơi không thích 30 fps. `Engine.max_fps = 30` trên A10 trung
  bình đúng 30 fps nhưng 13% frame 16.7 ms, 13% frame 50 ms (giới hạn bằng sleep, lệch pha vsync; bản GL không có Swappy).
- Render trên thread riêng (`rendering/driver/threads/thread_model=2`): màn hình đen, lỗi `texture_allocs_cache` rồi tắt
  app (Android không chuyển GL context sang thread render).
- Spine nửa tần suất cho mọi cá thường / spine ≥ 12 slot: bớt ~1 ms mà animation giật hơn.
- Ẩn mesh slot spine rỗng (`set_hide_empty_meshes`): số canvas item 206–331 → 36 nhưng render không đổi. Vẫn bật.
- Render 640x1136 (`stretch/mode="viewport"`): lợi ít, chữ mờ trên màn 1080p.
- Không phải lỗi nhân CPU: vào room, scheduler tự đưa luồng game lên nhân lớn A73 1.56 GHz; nhiệt ổn.

### Cách đo

- **Trên máy: `[FrameLog]`.** Bật bảng FPS (cheat menu → FPS, F3 / chạm 3 ngón ở bản không phải live), đọc
  `adb logcat -v time godot:I '*:S' | grep FrameLog`. Mỗi 2 giây (`scripts/core/debug_overlay.gd`):
  - dòng 1: frame avg / max ms, số frame > 33 / 50 ms, draw call, object, node;
  - dòng 2: `nodes` / `after` / `draw` / `wait`, số tween, các phần `DebugOverlay.addPart` (`fishClockHit`, `fishView`,
    `bulletMove`, `autoFire`, `seatProc`, `particleProc`, `particles`, `gb*`, `ofGold`…), `net` theo id gói tin;
  - dòng `spine` (spine vá): ms mỗi frame của `anim_update`, `apply`, `world`, `sort`, `meshes`, `draw`;
  - khi frame trung bình > 18 ms (tối đa 10 s một lần): `census` (node đang process / canvas item đang hiện theo loại)
    và `batches` (ước tính draw call theo thứ tự vẽ: texture / font / mesh / material / vùng cắt mở nhiều run nhất,
    khớp draw call thật ±5%).
- **A/B trên cùng lượt chơi** (so công bằng, tải giống nhau): thêm một công tắc static vào thư viện (như
  `SpineSprite.set_update_in_place`, `set_merge_additive`), cho `DebugOverlay._logSpine` đổi công tắc mỗi cửa sổ 2 giây
  và in trạng thái, rồi tách log theo trạng thái. So hai lượt chơi khác nhau thì tải chênh quá nhiều.
- **simpleperf** (cần `debuggable true` tạm trong `android/build/build.gradle`): `simpleperf record --app
  com.twincorp.bancaonline -e cpu-clock -f 2000 --duration 30 -g`, report bằng simpleperf trong NDK với
  `--comms "GLThread <tid>"`.
- **Trên PC:** `tests/scene/test_room_perf.gd` (`PERF_PARTS=1`, `PERF_DUMP_PROCESS=1`, `PERF_BATCHES=1`,
  `PERF_GROUPS=1`). PC nhanh hơn A10 ~10–15 lần nhưng tỉ lệ giữa các phần giống nhau.
- Fps thật không cần bảng FPS: `adb shell dumpsys SurfaceFlinger --latency '<lớp SurfaceView - ...>'`.

## Kiểm tra trên máy thật

Máy gợi ý: Redmi 9A / 10A, Galaxy A12 / A13, Helio G35 / G85, 3–4 GB RAM, Android 10–12.

- Bảng thông số: nút FPS trong cheat menu (bản không phải live bật sẵn). Dòng 1 "GL verts" = số tam giác, dòng 2 "GL calls"
  = draw call, dòng 3 = fps / giây mỗi frame. Đọc sau khi vào màn hình ~5 s.
- Màn hình cần thử: login → lobby lần đầu; lobby rồi mở túi đồ và Event30; room đông cá 4 người bắn; gacha rồng / boss;
  Endless Boss; popup Event16 / Event30; mở túi mù; Bầu Cua; ẩn app (thanh toán, quảng cáo, home) rồi mở lại — game khởi
  động lại tức là bị tắt vì thiếu RAM.
- Bộ nhớ: `adb shell dumpsys meminfo com.twincorp.bancaonline` ở lobby và room (TOTAL PSS, dòng Graphics / GL mtrack);
  trên ~1.3 GB thì máy 3 GB sẽ tắt app.
- Nhiệt: chơi room 10 phút xem fps có tụt dần.
- Logcat: `adb logcat | grep -iE "lowmemorykiller|lmkd|godot"`.
