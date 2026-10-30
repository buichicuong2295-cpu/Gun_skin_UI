---
name: simulator
description: Mở game iCá (Godot) ngoài editor trong cửa sổ cỡ điện thoại và tự điều khiển nó — chụp màn hình, bấm, vuốt, gõ chữ, đọc scene tree, chạy GDScript trong game. Dùng khi user nói "mở game", "chạy game", "chơi thử", "test thử trên game", "chụp màn hình game", "bấm nút X / vào màn Y trong game", "xem game đang hiện gì", hoặc khi cần kiểm tra một thay đổi trên game thật thay vì chỉ chạy test.
---

# Simulator: mở game và lái nó

Chi tiết đầy đủ: `tools/simulator/README.md`. Tóm tắt cho agent:

## Mở game

```powershell
powershell -ExecutionPolicy Bypass -File tools\run-game.ps1 -Control      # run_in_background: game chạy tới khi đóng
```
- Luôn có `-Control` (không có thì không lái được). `-Log` để giữ log ở `logs\simulator_*.log`; `-Scene res://...` để mở thẳng một scene.
- Godot tự chọn: `-Godot`, `$env:ICA_GODOT_BIN`, `$env:GODOT_BIN` (bản 4.6 của m3 cũng được, script tự đổi sang 4.7 cùng thư mục), `godot`.
- Checkout mới chưa có `.godot/`: import một lần trước (`Godot_v4.7.2-stable_win64_console.exe --headless --path . --import`, 10–15 phút), không thì màn hình xám và log báo `Identifier "..." not declared`.
- Server lấy từ `config_env.json` (copy `config_env.example.json`); không có file → `local`, không đăng nhập được. Đăng nhập bằng ID cần `UserId` trong file đó — chưa có thì hỏi user.
- User muốn tự chơi: bảo họ double-click `tools\run-game.bat` (luôn bật điều khiển), agent vẫn lái được cùng lúc.

## Lái game

```powershell
$ctl = "tools\simulator\sim_ctl.ps1"
powershell -File $ctl screenshot $env:TEMP\g.png   # rồi Read ảnh để nhìn — làm trước mỗi thao tác
powershell -File $ctl click "Play"                 # Button có chữ chứa "Play"
powershell -File $ctl tap 240 700                  # toạ độ = pixel của ảnh screenshot; in ra Control bị bấm ("world" = phòng chơi)
powershell -File $ctl drag 200 600 260 600
powershell -File $ctl text "100007"                # vào ô đang focus (tap ô trước)
powershell -File $ctl key KEY_ESCAPE
powershell -File $ctl ui                           # các Control đang hiện + vị trí: tìm nút khi không có chữ
powershell -File $ctl tree 3
powershell -File $ctl eval "_mcp_print(get_tree().current_scene.name)"
powershell -File $ctl eval @$env:TEMP\code.gd      # code có dấu " thì để trong file
powershell -File $ctl eval "get_tree().quit()"     # đóng game
```
- Mỗi lệnh chờ game kết nối tới ~1 s; "Game did not connect" = game chưa mở bằng `-Control` (hoặc khác `-Port`, mặc định 6530).
- Bấm làm đổi màn có thể không có trả lời → chụp lại màn hình.
- Vài màn hit-test bằng vị trí chuột thật (Event16Layer, FishSkinTabUI, NocIndexMarketTab, interact_popup): tap giả không trúng, dùng `eval` gọi thẳng hàm xử lý.
- Báo user bằng ảnh chụp màn hình khi có thay đổi giao diện.
