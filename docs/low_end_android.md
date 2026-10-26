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

## Trạng thái trên Galaxy A10 và việc chưa thử (2026-10-26, nhánh low-ram-android)

Bản release (bản debug chậm hơn nhiều, đừng đo bằng bản debug): mở game PSS ~470 MB (trước bị tắt app); login / lobby 60 fps;
lobby + popup khuyến mãi lớn 50–60 fps (GPU ~90%); room ít cá 60 fps; room đông cá 37–44 fps (23–27 ms, bản JS gần 60).
Room đông cá giờ nghẽn ở CPU (GDScript), không còn ở draw call. Đo bằng `[FrameLog]` (bật bảng FPS, `adb logcat | grep FrameLog`).

Đã thử, không giữ: render 2D 640x1136 (`window/stretch/mode="viewport"`): lobby đỡ chút nhưng hình mờ trên máy màn 1080p;
spine nửa tần suất cho mọi cá thường ở máy yếu: không đo được khác biệt trên A10.

Chưa thử (theo thứ tự nên làm):
1. Render trên thread riêng (`rendering/driver/threads/thread_model`): script và vẽ đang chung một thread, A10 có 8 nhân.
   Rẻ nhất, có thể lợi nhiều; Godot còn đánh dấu thử nghiệm → test kỹ crash / lỗi hình.
2. Đo từng phần trên máy (RoomScene._process, Fish._process, đạn, tween, spine) trong `[FrameLog]` trước khi tối ưu tiếp.
3. Đưa phần nóng sang GDExtension C++ (di chuyển cá theo orbit, va chạm đạn–cá, updateView cá / đạn): chắc chắn nhất để
   room đông lên gần 60 fps, việc lớn (vài ngày), giữ khớp logic server.
4. Bớt GDScript mỗi frame: chỉ updateView cá trên màn hình, bớt tween riêng từng cá (~68 tween), cache `meta.get` /
   `has_node` trong `Fish.updateView`.
5. Khựng khi chuyển màn hình / cá lớn, hiệu ứng xuất hiện lần đầu (130–750 ms): tải trước, tạo sẵn node, làm nóng shader (mục 6).
6. Build spine arm64 với `tools/spine/spine_godot_4.2_batch_slots.patch` (máy 64-bit cũng được gộp mesh).
7. Render 640x1136 chỉ khi `GC.isLowEndDevice()` (đã thử: lợi ít, hình mềm hơn).
8. Ẩn lobby khi popup toàn màn hình mở (mục 5) — đỡ GPU ở lobby.
9. Tải spritesheet theo tính năng (mục 2, ~580 MB tải sẵn) — giảm RAM, không tăng fps.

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
