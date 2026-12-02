# ica_client_gd

Client ICA (bắn cá) port từ `client_master` (Cocos JS) sang Godot 4. Kế hoạch và tiến độ: [plans/migration_plan.md](plans/migration_plan.md).

## Chạy game

1. Cài [Git LFS](https://git-lfs.com) (một lần mỗi máy): `git lfs install`
2. Clone: `git clone https://gitlab.zingplay.com/ica/ica_client_gd.git`
   (đã clone trước khi cài LFS thì chạy `git lfs pull` để tải ảnh / âm thanh)
3. Cài [Godot 4.7.2](https://godotengine.org/download/archive/4.7.2-stable/) (bản thường, không phải .NET).
4. Copy `config_env.example.json` thành `config_env.json` ở thư mục gốc (file này không commit, mỗi người một cái)
   rồi sửa theo ý; các key được giải thích ngay trong file mẫu:
   `ServerConnect`: `local` | `dev` | `sandbox` | `live` | `happy` (không có file → `local`; mẫu để `sandbox`).
   `UserId`: id đăng nhập bằng ID (màn login → đăng nhập ID). `"PacketLog": true` để ghi mọi gói tin ra `user://packets.log`.
   Bản web (`tools/web_export`) pack luôn file này: server của bản web là server trong file của máy export.
5. Mở project bằng Godot (lần đầu import mất vài phút) rồi F5.

Chạy không cần mở editor: `godot --headless --path . --import` (lần đầu), sau đó `godot --path .`.

> **Import hai lần.** `.godot/` không nằm trong git, nên checkout mới phải import lại. Lần import đầu trên máy trống
> không tạo file Spine (`.spjson`, `.spatlas` trong `.godot/imported`): game vẫn chạy nhưng súng skin, fish Spine và
> icon sự kiện không hiện, log báo `set_skin_by_name on null` / `Native Spine object not set`. Chạy
> `godot --headless --path . --import` **thêm một lần nữa** (hoặc mở project trong editor một lần rồi đóng) là đủ.

## Asset (`assets/common`, `assets/markets`, `scenes/ccs`, `scenes/content`)

Các thư mục này **sinh tự động** từ `client_master` bằng `tools/pipeline` — không sửa tay, sửa ở `client_master` rồi build lại.
Chúng được commit (ảnh, âm thanh, font qua Git LFS — xem `.gitattributes`) để clone về là chạy được.

Cập nhật asset khi `client_master` đổi (cần `client_master` đặt cạnh repo này, Python 3, Node.js):

```bash
cd tools/pipeline && npm install && cd ../..      # lần đầu
python tools/pipeline/run_all.py --market vn       # --client <đường dẫn client_master> nếu không đặt cạnh
godot --headless --path . --import
```

Rồi commit riêng các thư mục asset trên (một commit "assets: ..." tách khỏi code).

## Chạy bản thử skin (QA) từ một bản clone mới

Cần: Git LFS, Godot 4.7.2 (bản thường), Node.js 24 trở lên. Không cần VPN: server QA chạy ngay trên máy, độc lập với server ICA.

```powershell
git lfs install
git clone https://github.com/buichicuong2295-cpu/Gun_skin_UI
cd Gun_skin_UI
$env:ICA_GODOT_BIN = "D:\đường\dẫn\tới\Godot_v4.7.2-stable_win64.exe"   # hoặc truyền -Godot <exe hoặc thư mục> cho script
tools\qa-play.bat
```

`tools\qa-play.bat` (chạy lại bao nhiêu lần cũng được, bước nào xong rồi thì bỏ qua) tự làm: tạo `config_env.json` từ `config_env.qa.example.json`,
import Godot đến khi có file Spine (lần đầu mất vài phút), `npm ci` cho server, bật server QA ở `127.0.0.1:8789` và mở game.
Khách mới vào là có sẵn súng Ca Sĩ Nhí.

Tiến độ chơi (ngọc, skin đã ghép/trang bị) **không nằm trong git** (mỗi người một bộ): nó ở `%APPDATA%\ICA-Skin-QA` và `tools\ica_skin_qa_server\data`.
Muốn mang sang máy khác: đóng game và server, rồi `tools\qa-progress.ps1 -Export D:\qa_progress.zip`; ở máy kia, sau khi chạy `qa-play.bat`
một lần, đóng game và server rồi `tools\qa-progress.ps1 -Import D:\qa_progress.zip`, rồi chạy lại `qa-play.bat`.

## Simulator

Chạy game ngoài editor trong cửa sổ cỡ điện thoại, và cho agent lái từ dòng lệnh (chụp màn hình, tap, vuốt, chạy GDScript):
double-click `tools\run-game.bat`, rồi `tools\simulator\sim_ctl.ps1`. Chi tiết: [tools/simulator/README.md](tools/simulator/README.md).

## Bản web (prototype)

Cách nhanh nhất: nhờ agent "xuất bản web prototype `<tên>` gồm màn A, B rồi deploy" — agent làm theo
[.claude/skills/web-export/SKILL.md](.claude/skills/web-export/SKILL.md).

Bản web chỉ mang theo hình ảnh, âm thanh, hoạt ảnh mà prototype dùng, để nhẹ hơn bản đầy đủ (vài chục MB thay vì vài trăm).
"Danh sách đồ mang theo" (gọi tắt là profile, file `tools/web_export/profiles/<tên>.txt`) được ghi tự động khi chơi thử
qua các màn đó; thiếu hình chỗ nào thì chơi thêm chỗ đó. Ba bước, chạy trên máy dev (không qua CI):

1. `tools\web_export\record.ps1 -Name <tên>` — mở game, chơi qua các màn cần có, đóng game: ghi danh sách.
2. `tools\web_export\export.ps1 -Name <tên>` — xuất bản web ra `build\web\<tên>` (bỏ `-Name` = bản đầy đủ).
3. `tools\web_export\deploy.ps1 -Name <tên>` — đưa lên https://ica-gd.zingplay.dev (cần đăng nhập ZPS để xem).

Bản web giữ khung dọc như điện thoại: mở trên máy tính thì game nằm giữa, hai bên viền đen.

## Build trên CI

`tools\gitlab-cli\run.bat` (Node): chọn branch → APK / IPA / CDN → môi trường → build folder, rồi trigger pipeline. Xem [tools/gitlab-cli/README.md](tools/gitlab-cli/README.md).

## Test

```bash
bash tools/scripts/run_tests.sh --no-pipeline                                  # toàn bộ
godot --headless --path . res://tests/runner.tscn -- res://tests/scene/test_event16.gd   # một test
```

Các test `tests/scene/live_*.gd` cần mạng và `config_env.json` trỏ tới dev/sandbox (không có thì bỏ qua).
