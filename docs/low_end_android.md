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
   có người nghe. A10 room đông cá: 450–600 → 175–195 draw call, 37–44 → 22–23 ms. **Mới có trong `bin/android/*.arm32.so`**:
   arm64 / iOS / Windows vẫn là bản spine chính thức (build arm64 như arm32 với `arch=arm64`; iOS / Windows cần Mac / MSVC).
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

## Trạng thái trên Galaxy A10 và việc chưa thử (2026-10-27, nhánh low-ram-android, chưa commit)

Đo bằng bản release trên A10, room Long Cung server live 4 người bắn (bản debug chậm hơn nhiều, đừng đo bằng bản debug).
Đầu ngày 2026-10-26: room đông 23–30 ms, lúc nặng 40–60 ms. Sau các việc dưới: room đông chủ yếu **17–22 ms**
(45–58 fps), lúc nặng nhất (~1500 node, ~40 spine, 700 hạt particle) ~25 ms. Chưa giữ được 60 fps (16.7 ms).

### Đo trên máy: `[FrameLog]`

Bật bảng FPS (cheat menu → FPS, hoặc F3 / chạm 3 ngón ở bản không phải live), đọc `adb logcat | grep FrameLog`.
Mỗi 2 giây (`scripts/core/debug_overlay.gd`):
- dòng 1: frame avg / max ms, số frame > 33 / 50 ms, draw call, object, node;
- dòng 2: `nodes` (process của mọi node, đo bằng hai node mốc process_priority thấp nhất / cao nhất), `after`
  (tween, timer, lệnh deferred, gồm vẽ mesh spine), `draw` (render trên main thread, từ `frame_pre_draw` tới
  `frame_post_draw`), `wait` (chờ swap / vsync / GPU), số tween; các phần `DebugOverlay.addPart` (RoomScene:
  `fishClockHit`, `fishView`, `bulletMove`, `autoFire`...; `fishProc`, `seatProc`, `particleProc` / `particleDraw` /
  `particles`; một phát bắn: `gb*` trong `genBullet`, `ofGold` / `ofExp` trong `onOpenFire`); `net`: thời gian xử lý
  gói tin theo id (ms mỗi frame / số gói);
- dòng `spine` (chỉ spine arm32 đã vá): ms mỗi frame của `anim_update`, `apply`, `world`, `sort`, `meshes`, `draw`
  (`SpineSprite.get_profile()`, gọi bằng `ClassDB.class_call_static` nên spine chính thức trên PC không lỗi);
- dòng `census` (khi frame trung bình > 18 ms, tối đa 10 s một lần): node đang process theo script / class, canvas
  item đang hiện theo loại.

Trên PC: `tests/scene/test_room_perf.gd` với `PERF_PARTS=1` (in các dòng trên), `PERF_DUMP_PROCESS=1`,
`PERF_BATCHES=1`, `PERF_GROUPS=1` (+ `PERF_GROUPS_ROOT=`: draw call của từng nhánh UI, room dừng lúc đo).
PC nhanh hơn A10 ~10–15 lần nhưng tỉ lệ giữa các phần giống nhau, nên thử trên PC trước rồi mới đưa lên máy.

### Đã làm và hiệu quả (A10)

| Việc | File | Hiệu quả |
|---|---|---|
| `Fish._process` chỉ bật cho cá có việc mỗi frame (spine nửa tần suất, frame anim, hiệu ứng rồng / lễ hội) | `scripts/room/logic/fish.gd` (`_refreshProcess`) | `fishProc` 1.3–2.7 → 0.05–0.25 ms |
| Va chạm đạn–cá: loại sớm cặp ở xa ngay trong vòng lặp | `RoomScene.checkCollision` | nhỏ, chưa đo riêng |
| Spine: bỏ `sort_slot_nodes` khi không có SpineSlotNode và con không đổi | `SpineSprite.cpp` | 0.6–0.76 → 0.01–0.03 ms |
| Spine: gom dữ liệu mesh vào vector C++, chép một lần mỗi mesh (trước: ~8 lượt gọi engine mỗi slot) | `SpineSprite.cpp` (`finish_batch`) | ~8 → ~5 µs mỗi slot (~40%) |
| Particle Cocos: mỗi thuộc tính một `Packed*Array` (trước: Dictionary mỗi hạt), vẽ bằng một `MultiMesh` | `scripts/common/cc_particle_system.gd` | ~18 → ~7 µs mỗi hạt; vẽ 0.5–1.2 → ~0 ms; 175 hạt 4.4 → 1.4 ms |
| Cache 1 s cho buff tốc độ bắn (`playAnimShoot` duyệt cả túi đồ mỗi phát bắn của mỗi ghế) | `ItemsManager.getItemsBuffWithAttributeTypeCached`, `gun_skin.gd` | hiệu ứng súng ~0.9 → ~0.17 ms mỗi phát; `INGAME_OPEN_FIRE` ~1.8 → ~1.2 ms mỗi gói |

| Boss sứa (Megalot): icon vàng của bộ đếm load lại từ đĩa mỗi frame → cache texture trong `ResMgr`; danh sách avatar parse JSON mỗi lần chọn → parse khi đổi; ảnh avatar trong cache đĩa giải mã trên worker thread; tải trước CCS / spine Megalot | `res_mgr.gd`, `avatar_module.gd`, `async_sprite.gd`, `resource_manager.gd` | nodes 22–24 → 13–17 ms lúc sứa; khựng lúc sứa xuất hiện 146 → 40 ms (`tests/scene/test_megalot_perf.gd`) |
| Particle Cocos: phần tính hạt trong C++ (`CCParticleCore` trong bản vá spine), GDScript chỉ còn bộ phát; không có class này (spine chính thức) thì chạy vòng lặp GDScript cũ | `cc_particle_system.gd`, `CCParticleCore.cpp` | 969 hạt 6.8 → ~0.7 ms (đạn mặt trời trúng cá 200 hạt, nổ thưởng lớn 809 hạt) |
| Vệt đạn mặt trời: `CPUParticles2D` của Godot thay cho particle Cocos | `bullet.gd` (`_createSunTrail`) | PC 12 vệt 0.51 → 0.03 ms |
| Vệt cầu vồng (`CCMotionStreak`): cả dải một lần vẽ (`canvas_item_add_triangle_array`) thay vì mỗi đoạn một polygon | `cc_motion_streak.gd` | ít draw call, hết lỗi "triangulation failed" mất đoạn |
| Spine: mesh không đổi số đỉnh / texture thì cập nhật buffer tại chỗ, không `queue_redraw` + `canvas_item_clear` + `add_mesh` mỗi frame; SpineSprite không tự redraw (chỉ editor / debug) | `SpineSprite.cpp` (`update_in_place`) | A/B cùng lượt chơi: `after` 3.3 → 1.7 ms, frame −0.3 ms |
| Spine: slot thường và slot cộng sáng (material mặc định) vẽ chung một shader premultiplied alpha (vertex cộng sáng có u + 2) → không tách run ở mỗi lần đổi blend | `SpineSprite.cpp` (`ICA_MERGED_SHADER`), test `tests/scene/test_spine_merged_blend.gd` | A/B: draw call spine 63 → 31, cả frame 228 → 198, frame −0.8 ms |
| Vầng sáng đạn super mode `z_index -1`: mọi vầng sáng vẽ trước mọi viên đạn (trước: xen kẽ, 2 draw call mỗi viên). Khác Cocos khi hai viên đè nhau: vầng sáng viên sau không còn phủ viên trước | `bullet.gd` (`powerUp`) | chưa đo trên máy |

Spine vá có trong `bin/android/libspine_godot.android.template_release.{arm32,arm64}.so`, build từ spine-runtimes 4.2.120
(`e7dc143`) + `tools/spine/spine_godot_4.2_batch_slots.patch` (+ `godot_cpp_4.5_arm32_alignas.patch` cho arm32) bằng
NDK 28.1 (`python -m SCons platform=android arch=arm32|arm64 target=template_release`). Bản debug Android, iOS, Windows
vẫn là spine chính thức: không có `CCParticleCore` / `get_profile`, game tự chạy đường GDScript.

Đo draw call trên máy: dòng `[FrameLog] batches` (cùng lúc với `census`) đi theo thứ tự vẽ (canvas layer, z, cây), in
các khoá (texture / font / mesh spine / material / vùng cắt) mở nhiều run nhất; ước tính khớp draw call thật ±5%.
Room ~250 draw call: spine ~95 (trước khi gộp blend), chữ font mặc định 22–30, `super_mode` 12–20 + `gun-n-bullet`
10–17 (vầng sáng / đạn xen kẽ), bảng freemode trong `PanelContainer` cắt 21 (7 ô × khung / icon / chữ), đuôi cáo
`fox-1` 11–16 (2 đuôi trên mỗi viên đạn).

### Đã thử, không giữ

- Render trên thread riêng (`rendering/driver/threads/thread_model=2`, thử bằng `assets/override.cfg` trong APK): màn
  hình đen, lỗi `texture_allocs_cache` liên tục rồi tắt app. Android không chuyển GL context sang thread render
  (`DisplayServerAndroid` không có `gl_window_make_current`).
- Spine nửa tần suất cho spine ≥ 12 slot (`SpineSprite.set_half_rate_min_slots`, còn trong bản vá, mặc định tắt): chỉ
  bớt ~1 ms (3.4–3.8 so với 4.3–4.9 ms) mà animation boss giật hơn.
- Ẩn mesh slot spine rỗng (`set_hide_empty_meshes`, A/B trên máy): `SpineMesh2D` đang hiện 206–331 → 36 nhưng render
  không đổi (7.5–7.9 ms). Số canvas item không phải chỗ tốn. Vẫn bật (không hại).
- Bóng cá: chỉ có ở cá frame trong `Fish.haveShadow` (cá nhỏ), dùng cùng texture với cá nên không làm vỡ batch; phòng
  Long Cung không có bóng nào.
- Xếp lại z_index để gộp draw call (đo, chưa sửa): render trên A10 ~20 µs mỗi draw call + ~3 ms cố định (login 19 draw
  call ~3 ms, room ~180 ~7.5 ms). Room PC khi ẩn spine 94 draw call: 4 ghế 40 (ghế mình 16, ghế khác 8; mỗi Label ~2
  vì nằm xen giữa ảnh atlas; avatar tải về là texture riêng), `fishLayer` 14, `effectLayer` 11, item skill 8, icon sự
  kiện 7. Gộp label 4 ghế bớt ~12–15 draw call (~0.3 ms), làm hết ước tính ~0.6–0.8 ms, dễ làm chữ đè lên hiệu ứng.

### Frame room đông còn lại (A10, ms)

| Phần | ms | Gồm |
|---|---|---|
| `draw` (render main thread) | 7.5–8.5 | gần như cố định, theo số draw call |
| `nodes` | 6–8 (nặng 10–16) | spine ~4 (`apply` 0.8–1.4, `meshes` 0.8–1.5), RoomScene 2–3, particle 0–1.5, mạng 0.5–2 |
| `after` | 2–3 | tween (~100–150 cái), vẽ mesh spine 1–2 |
| `wait` | 2.5–3 | swap / GPU |

### Phương án mới (2026-10-27)

Mục tiêu là tăng fps thật (60 fps), không khoá fps thấp hơn.

- A. **Đã thử, bỏ: khoá room 30 fps mặc định cho máy yếu** (setting "tiết kiệm pin"): người chơi không thích 30 fps.
  Ghi lại kết quả đo: `Engine.max_fps = 30` trên A10 chạy trung bình đúng 30 fps nhưng 13% frame 16.7 ms, 13% 50 ms
  (Godot giới hạn bằng sleep, lệch pha với vsync; bản GL không có Swappy). Bộ điều nhịp bằng plugin Java
  (`GodotActivity.getHostPlugins` + `GodotPlugin.onGLDrawFrame` chạy sau `GodotLib.step`, trước swap →
  `eglPresentationTimeANDROID`) build được nhưng bỏ cùng mục A, chưa đo.
- B. **Đã đo: không phải lỗi nhân CPU.** Exynos 7884 = 6 nhân A53 1.35 GHz (cpu0–5) + 2 nhân A73 1.56 GHz (cpu6–7).
  Ở màn login luồng game (`GLThread`) chạy nhân nhỏ, vào room scheduler tự đưa lên cpu6–7, xung 1.56 GHz. Nhiệt pin
  34 → 35 °C sau 6 phút. Đo: `top -H -b -n 2 -d 2 -p <pid> -s 3 -o TID,CPU,%CPU,CMD` (dòng TID = PID là tổng cả app,
  không phải luồng Java), fps thật không cần bảng FPS: `dumpsys SurfaceFlinger --latency '<lớp SurfaceView - ...>'`.
- C. **Chất lượng thấp cho máy yếu (bớt việc, không cần nhanh hơn):** particle Cocos `totalParticles` × 0.5 (lúc nặng
  700 hạt ≈ 5 ms), bớt số xu / chữ bay khi bắt cá (mỗi xu một node + tween), tắt hiệu ứng nền / ánh sáng phụ trong room,
  ghế người khác không chạy hiệu ứng bắn (chỉ xoay súng). Mỗi thứ một cờ đọc `GC.isLowEndDevice()`.
- D. **Giải mã gói tin trong C++** (mạng 0.5–2 ms mỗi frame, `INGAME_OPEN_FIRE` ~1.2 ms mỗi gói): gói tin đọc từng
  field bằng GDScript (`scripts/network/in_packet.gd`, `flat_buf.gd`); cần đo trước phần đọc gói so với phần xử lý
  (hiệu ứng bắn) — nếu đọc gói chiếm phần lớn thì một hàm GDExtension đọc cả gói theo mô tả field.
- E. **Render ở độ phân giải thấp** (`window/stretch/mode="viewport"` chỉ trên máy yếu, đặt lúc chạy bằng
  `get_tree().root.content_scale_mode`): A10 720x1520 → 640x1136, bớt phần `wait` (GPU) ~25%, chữ hơi mờ. Lợi nhỏ, thử
  sau A.
- F. **Typed GDScript ở vòng lặp nóng:** phần lớn đã có kiểu (RoomScene 509 biến có kiểu / 30 không, fish.gd 128 / 3),
  còn lại là `Array` / Dictionary không kiểu trong vòng lặp. Lợi nhỏ, chỉ làm khi đang sửa đúng chỗ đó.

### Chưa thử (theo thứ tự nên làm)

1. Bớt tween khi bắn: `GuiUserInRoom.runEffectFire` + `actionRotate` tạo 3–4 tween mỗi phát (giật súng, chớp lửa, xoay
   súng, xoay cánh) → tính theo thời gian trong `GuiUserInRoom._process`. Chữ "+vàng" / exp bay lên: 2–3 tween mỗi
   label → một vòng lặp chung hoặc một tween mỗi label.
2. Label vàng 4 ghế (`updateGoldText`, ~0.3 ms mỗi phát): gán chữ + đo độ rộng (shape font) mỗi phát → cập nhật tối đa
   ~10 lần / giây, hoặc node vẽ số từ atlas bitmap font (không shape).
3. `INGAME_FIRE` (bắt được cá, 1–2 ms mỗi gói): thêm mốc đo trong `onResponseFire` (`showRewardEff`, `showExpEff`,
   particle thưởng lớn, `catchFish`) rồi sửa phần tốn nhất.
4. Spine còn ~5–6 ms trong `nodes` (`apply` + `world` ~2–2.5, `meshes` ~3 gồm đẩy vertex buffer): bỏ qua spine ngoài
   màn hình (đo trước xem bao nhiêu con), cá nhỏ ở xa nửa tần suất.
5. Spine vá cho iOS / Windows (cần Mac / MSVC).
6. Gộp draw call UI: bảng freemode (xếp khung / icon / chữ của 7 ô cho cùng loại liền nhau), chữ xen giữa ảnh, đuôi cáo
   (z +1: đuôi lên trên lưới, khác hình cũ, chờ quyết định).
7. Đưa phần nóng của room sang GDExtension C++ (di chuyển cá, va chạm, updateView): việc lớn, nếu các mục trên chưa đủ.
8. Khựng khi chuyển màn hình / cá lớn / hiệu ứng lần đầu (130–750 ms): tải trước, tạo sẵn node, làm nóng shader.
9. Ẩn lobby khi popup toàn màn hình mở (lobby nghẽn GPU: render CPU 6.5 ms, frame 18 ms).
10. Tải spritesheet theo tính năng (~580 MB tải sẵn): giảm RAM, không tăng fps.
11. Lỗi thấy khi đo: tài khoản 0 vàng bấm vào room thì màn hình tối, 15 fps, Shop không hiện (log: thiếu frame
    `e15_token.png`, 3 lần `SHOP_INFO`).

Ngoài code: image zunner (CI) cần thêm engine Godot 32-bit (`libgodot_android.so` armeabi-v7a) thì APK từ CI mới chạy trên
máy 32-bit.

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
