# Simulator

Chạy game trong Godot player (ngoài editor), cửa sổ cỡ điện thoại — giống
simulator của Cocos — và lái nó từ xa bằng dòng lệnh: chụp màn hình, tap, vuốt,
bấm nút, đọc scene tree, chạy GDScript bên trong game. Không cần mở editor,
không cần godot-mcp server.

Chép từ `m3/godotclient` (`tools/simulator`, `tools/run-game.*`,
`addons/godot-mcp/pilot_runtime.gd`). Khác bản m3:

- `pilot_runtime.gd` nằm ở đây thay vì `addons/godot-mcp/` — ica không có plugin
  godot-mcp, và `tools/*` nằm trong `exclude_filter` của mọi preset nên không lọt
  vào bản build. Sửa bên m3 thì chép lại nguyên file.
- Port mặc định **6530** (m3: 6520), để chạy song song hai game không lái nhầm.
- Cửa sổ mặc định 480x852 (`window_*_override` trong `project.godot`).
- Không có phần board match-3 trong `tap`/`drag`.

| File | Vai trò |
|---|---|
| [`../run-game.ps1`](../run-game.ps1) / [`.bat`](../run-game.bat) | Launcher. `.bat` để double-click: luôn bật `-Control`, giữ cửa sổ khi lỗi |
| [`sim_boot.tscn`](sim_boot.tscn) / [`sim_boot.gd`](sim_boot.gd) | Scene boot khi có `-Control`: gắn `GPRuntime` rồi chuyển sang scene thật |
| [`pilot_runtime.gd`](pilot_runtime.gd) | `GPRuntime`: phía game, nhận lệnh qua TCP |
| [`sim_ctl.ps1`](sim_ctl.ps1) | Client điều khiển: mỗi lần chạy gửi một lệnh, in kết quả, thoát |

## Godot binary

Thứ tự tìm: `-Godot <path>` → `$env:ICA_GODOT_BIN` → `$env:GODOT_BIN` → `godot`
trên PATH. `ICA_GODOT_BIN` đứng trước vì `GODOT_BIN` hay được đặt cho project
khác (m3 dùng 4.6). Bản tìm được khác version trong `project.godot`
(`config/features`, hiện là 4.7) thì script lấy bản `Godot_v4.7*_win64.exe` mới
nhất nằm cùng thư mục (vd. `GODOT_BIN` trỏ `E:\Apps\godot\Godot_v4.6.3-...` thì
chạy `E:\Apps\godot\Godot_v4.7.2-...`); không có thì dừng và báo lỗi.

```powershell
[Environment]::SetEnvironmentVariable("ICA_GODOT_BIN", "E:\Apps\godot\Godot_v4.7.2-stable_win64.exe", "User")
```

- Bản GUI (`Godot_v*_win64.exe`) là app GUI-subsystem: PowerShell không chờ và
  không thấy stdout. Script tự đổi sang `<tên>_console.exe` nằm cạnh nếu có.
- `_console.exe` chỉ là wrapper: nó bỏ `_console` khỏi **tên của chính nó** để
  tìm engine cạnh bên. Đổi tên nó (vd. `godot.exe`) là hỏng —
  `Invalid wrapper executable name.`

Checkout mới clone (chưa có `.godot/`) phải import một lần — mở bằng editor,
hoặc `Godot_v4.7.2-stable_win64_console.exe --headless --path . --import` —
không thì mọi `class_name` báo `Identifier "..." not declared` và màn hình xám.

## Chạy game

```powershell
$run = "tools\run-game.ps1"
powershell -ExecutionPolicy Bypass -File $run                              # main scene, 480x852
powershell -ExecutionPolicy Bypass -File $run -Resolution 768x1024 -Log    # log ra logs\simulator_*.log
powershell -ExecutionPolicy Bypass -File $run -Scene res://scenes/main.tscn -UserArgs "--foo","bar"
powershell -ExecutionPolicy Bypass -File $run -Control [-Port 6530]        # để sim_ctl lái được
```

Không có editor debugger gắn vào, nên lỗi script chỉ in ra console (và file
`-Log`), game không bị dừng. `-UserArgs` đi sau `--`, đọc bằng
`OS.get_cmdline_user_args()`.

`run-game.bat` truyền mọi tham số sang `.ps1` và **luôn thêm `-Control`**.
Không muốn bật thì chạy thẳng `run-game.ps1`.

## Bạn chạy, agent lái

1. Double-click `tools\run-game.bat` (hoặc `run-game.ps1 -Control`) và chơi
   bình thường bằng chuột.
2. Bảo agent làm gì đó trên game đang chạy, vd. "chụp màn hình game", "bấm
   nút Chơi ngay". Agent gọi `sim_ctl.ps1` (bên dưới).

- Game chạy trước bao lâu cũng được: `GPRuntime` thử kết nối lại mỗi giây,
  không bao giờ bỏ cuộc. Không có ai kết nối thì game vẫn chạy bình thường.
- Mỗi lệnh `sim_ctl` kết nối → làm → ngắt, nên console game in
  `Disconnected from editor IPC` sau mỗi lệnh — bình thường.
- Bạn và agent dùng chung một cửa sổ. Agent không đụng chuột thật, nên bạn vẫn
  thao tác song song được, chỉ có thể giẫm chân nhau.
- Đổi port (`-Port`) thì báo agent dùng cùng port đó.

## Điều khiển (`-Control`)

Với `-Control`, game boot qua `sim_boot.tscn` thay vì vào thẳng scene.
`sim_boot` tạo node `GPRuntime` (`pilot_runtime.gd`) với port lấy từ
`--sim-port`, rồi chuyển sang `-Scene` (hoặc main scene).

`GPRuntime` là phía **client**: cứ mỗi giây thử kết nối `127.0.0.1:<port>`.
`sim_ctl.ps1` đóng vai editor — mở TCP server trên port đó, chờ game kết nối
(tối đa `-TimeoutSec`, mặc định 15 s), gửi một lệnh, đọc trả lời rồi đóng. Mỗi
lệnh vì vậy mất tới ~1 s để được nhận.

```powershell
$ctl = "tools\simulator\sim_ctl.ps1"
powershell -File $ctl screenshot [out.png]        # mặc định %TEMP%\sim_screenshot.png
powershell -File $ctl tap 240 700
powershell -File $ctl drag 200 600 260 600 [steps]
powershell -File $ctl click "Play"                # Button có text chứa "Play"
powershell -File $ctl key KEY_ESCAPE
powershell -File $ctl text "hello"                # vào LineEdit/TextEdit đang focus
powershell -File $ctl tree [max_depth]
powershell -File $ctl ui                          # Control đang hiện, kèm rect
powershell -File $ctl props /root/Path/Node [prop ...]
powershell -File $ctl eval "_mcp_print(get_tree().current_scene.name)"
powershell -File $ctl eval @path\to\code.gd       # đọc code từ file
powershell -File $ctl cmd <command> '<params json>'   # lệnh GPRuntime bất kỳ
```

Port khác mặc định thì truyền `-Port` cho **cả hai** script. Wire format:
4 byte độ dài little-endian + JSON UTF-8 (`PacketPeerStream`).

### Lưu ý

- **Toạ độ** là pixel của ảnh `screenshot` (= pixel cửa sổ). Chuột thật không
  bị di chuyển, cửa sổ game không cần focus.
- `tap`/`drag` in ra path của Control nằm dưới điểm nhấn, hoặc `world` khi
  không có Control nào (phòng chơi, cá).
- Code hit-test bằng `get_global_mouse_position()` / `get_local_mouse_position()`
  thay vì vị trí của event (`Event16Layer`, `FishSkinTabUI`,
  `NocIndexMarketTab`, `interact_popup`) đọc con trỏ OS thật, nên tap giả ở đó
  không trúng — dùng `eval` gọi thẳng hàm xử lý.
- **`eval` và dấu nháy kép**: Windows PowerShell làm hỏng `"` khi truyền tham số
  sang process khác — code có chuỗi thì để trong file và dùng `eval @file.gd`.
  In kết quả bằng `_mcp_print(...)`.
- Nhấn mà làm đổi scene có thể không có trả lời (`sent, no reply (scene changed
  during the press?)`) — chụp lại màn hình để xem.
- `Port 6530 is busy` → một `sim_ctl` khác còn đang chạy. `Game did not connect`
  → game không được mở bằng `-Control`, hoặc sai port.
