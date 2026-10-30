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

## Simulator

Chạy game ngoài editor trong cửa sổ cỡ điện thoại, và cho agent lái từ dòng lệnh (chụp màn hình, tap, vuốt, chạy GDScript):
double-click `tools\run-game.bat`, rồi `tools\simulator\sim_ctl.ps1`. Chi tiết: [tools/simulator/README.md](tools/simulator/README.md).

## Bản web (prototype)

Hai bước, chạy trên máy dev (không qua CI): `tools\web_export\export.ps1 [-Name <profile>]` → `build\web\<profile>`, rồi
`tools\web_export\deploy.ps1 -Name <profile>` lên zdeploy (mặc định https://ica-gd.zingplay.dev). Profile = danh sách texture /
âm thanh / Spine cần pack, ghi bằng cách chơi qua các màn (`record.ps1`). Chi tiết cho agent và người: [.claude/skills/web-export/SKILL.md](.claude/skills/web-export/SKILL.md).

## Build trên CI

`tools\gitlab-cli\run.bat` (Node): chọn branch → APK / IPA / CDN → môi trường → build folder, rồi trigger pipeline. Xem [tools/gitlab-cli/README.md](tools/gitlab-cli/README.md).

## Test

```bash
bash tools/scripts/run_tests.sh --no-pipeline                                  # toàn bộ
godot --headless --path . res://tests/runner.tscn -- res://tests/scene/test_event16.gd   # một test
```

Các test `tests/scene/live_*.gd` cần mạng và `config_env.json` trỏ tới dev/sandbox (không có thì bỏ qua).
