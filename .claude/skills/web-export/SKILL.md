---
name: web-export
description: Xuất bản web (Godot HTML5) nhẹ cho một prototype iCá — chỉ pack texture / âm thanh mà các tính năng được chọn thực sự dùng, rồi chạy thử index.html trong trình duyệt. Dùng khi user nói "xuất web", "build web prototype", "export html5", "cho bản web chỉ có tính năng X", "gửi link web cho QC/PO xem", hoặc hỏi sao bản web nặng.
---

# Web export của prototype

Người nhờ thường không phải dev: họ nói "bản web chỉ cần đăng nhập + sảnh + event16". Việc của agent:
ghi profile bằng cách chơi qua đúng các màn đó, export, chạy thử, báo dung lượng và link.

## Nói với người không phải dev

Dùng lời của họ, không dùng "texture / Spine / pck / profile / dependency":
- Profile = **"danh sách đồ mang theo"** của bản web: hình ảnh, âm thanh, hoạt ảnh mà prototype dùng. Không có trong
  danh sách thì bản web không mang theo → nhẹ hơn. Danh sách được ghi **bằng cách chơi thử** qua các màn, không ai
  phải biết tên file.
- Thiếu hình / mất tiếng trên web = lúc chơi thử chưa đi qua chỗ đó → "chơi thêm chỗ đó một lần".
- Dung lượng nói bằng "trình duyệt phải tải khoảng X MB", không nói tên file.
- Hỏi phạm vi bằng màn hình họ thấy ("vào sảnh, mở event 16, quay 1 lần, nhận thưởng") chứ không hỏi tên tính năng trong code.

## Thành phần

| | |
|---|---|
| `tools/web_export/record.ps1 -Name <p>` | Mở game (simulator, `--verbose`), ghi mọi texture / âm thanh được load vào `tools/web_export/profiles/<p>.txt` (gộp với lần trước) |
| `tools/web_export/export.ps1 -Name <p>` | Export preset "Web" ra `build/web/<p>/index.html` + báo cáo `build/web/<p>-report.txt` |
| `tools/web_export/serve.ps1 -Dir build/web/<p>` | Server tĩnh `http://localhost:8060` (web export không chạy từ `file://`) |
| `addons/web_export_filter/` | EditorExportPlugin làm việc lọc (`WEB_PROFILE`) và đổi texture sang WebP (`WEB_TEXTURES`) |
| `tools/simulator/sim_ctl.ps1` | Lái game đang ghi: tap, drag, click, screenshot, eval (xem `tools/simulator/README.md`) |
| `tools/web_export/deploy.ps1 -Name <p>` | Deploy `build/web/<p>` lên một zdeploy app (mặc định https://ica-gd.zingplay.dev) |

## Quy trình

1. **Hỏi rõ phạm vi** nếu user chưa nói: những màn / tính năng nào phải chạy được. Tên profile: chữ thường, `-`/`_` (vd. `event16`).
2. **Ghi profile** — chạy nền rồi tự lái:
   ```powershell
   powershell -ExecutionPolicy Bypass -File tools\web_export\record.ps1 -Name event16   # run_in_background
   powershell -File tools\simulator\sim_ctl.ps1 screenshot        # nhìn màn hình
   powershell -File tools\simulator\sim_ctl.ps1 click "Play"      # / tap x y / drag ...
   ...đi qua MỌI màn, popup, hiệu ứng của tính năng (mở hết tab, chơi tới lúc nhận thưởng)...
   powershell -File tools\simulator\sim_ctl.ps1 eval "get_tree().quit()"   # đóng game -> record.ps1 ghi profile
   ```
   Cái gì không được load lúc ghi sẽ không có trong bản web (hiện thành ảnh trống / im lặng).
   Đăng nhập cần server: `config_env.json` (`ServerConnect`, `UserId`) — không có thì hỏi user ID test.
   User tự chơi cũng được: họ chạy `record.ps1` rồi đóng cửa sổ game khi xong.
3. **Xem profile** (`tools/web_export/profiles/<p>.txt`): nhóm theo thư mục, có MB. Màn loading của game preload
   sẵn ~200 file (~87 MB PNG gốc, `texture/sheet/` 67 MB) — đó là sàn của mọi profile, không phải lỗi ghi.
   Bỏ thứ không cần bằng cách xoá dòng; thêm thư mục bằng dòng `res://.../` .
4. **Export**: `powershell -ExecutionPolicy Bypass -File tools\web_export\export.ps1 -Name <p>`
   (lần đầu trên máy: Godot import hết project, ~10–15 phút; template web 4.7.2 phải có ở
   `%APPDATA%\Godot\export_templates\4.7.2.stable\web_dlink_nothreads_*.zip`).
5. **Chạy thử — bắt buộc trước khi báo xong**: `serve.ps1 -Dir build\web\<p>` (nền), mở `http://localhost:8060`
   bằng công cụ trình duyệt có sẵn (Chrome DevTools / Claude in Chrome / Puppeteer của skill chrome-devtools):
   - đợi qua màn loading, chụp màn hình;
   - đọc console: `Resource file not found: res://...` / `Failed loading resource` / `Can't open file` = thiếu
     trong profile → thêm dòng (hoặc thư mục) vào profile, export lại;
   - đi lại các màn của tính năng nếu lái được.
   `ERROR: ... MegalotGacha.png` có sẵn từ trước (atlas Spine trỏ file không tồn tại), không do profile.
6. **Báo user**: tổng MB của `build/web/<p>/` (pck + wasm), so với bản full nếu có, các thư mục nặng nhất từ
   `-report.txt`, ảnh chụp màn hình, và cách deploy (mục dưới).

## Khung màn hình

`project.godot`: `window/stretch/aspect.web="keep_width"` — bản web giữ ngang 640 như điện thoại: màn cao hơn thì
game dài ra (như Android, `expand`), màn rộng hơn (PC) thì khung dọc ở giữa, hai bên viền đen. Android / iOS giữ `expand`.

## Texture: vì sao WebP

802/860 texture import VRAM (đúng cho máy thật: ~1 byte/pixel trong GPU). Lên web, preset phải mang cả BPTC
(desktop) lẫn ASTC (điện thoại): cả game 1,2 GB, riêng màn login ~300 MB+. Mặc định `export.ps1` dùng
`-Textures webp`: plugin mã hoá lại ảnh gốc thành WebP lossy (q 0.85, `-Quality`) và trỏ đường dẫn cũ sang qua
`<path>.remap` — tải nhẹ hơn nhiều, đổi lại GPU giữ RGBA8 (4 byte/pixel) nên máy yếu có thể thiếu bộ nhớ khi mở
nhiều sheet. Ảnh vỡ / máy yếu crash → thử `-Quality 0.95` hoặc `-Textures vram`. Bản Android / iOS không bị ảnh hưởng.

## Deploy (bước 2, tách khỏi build như m3)

Build ở máy (bước 1, `export.ps1`), deploy từ máy — không qua GitLab CI (`tools/gitlab-cli` chỉ build apk / ipa / cdn):
`powershell -ExecutionPolicy Bypass -File tools\web_export\deploy.ps1 -Name <p> [-AppId <id> -Url <url>]` — gzip sẵn,
đóng image `tools/web_export/docker/Dockerfile` (nginx) và `zdeploy app deploy --local`. Mặc định app `ica-gd`
(`bIfKcCv5-JodlIhzWlRHE`, https://deploy.zingplay.com/sites/524068) → https://ica-gd.zingplay.dev; deploy chỗ khác
thì hỏi user app nào (`zdeploy app list`, domain: `zdeploy domain list -a <id>`). Cần `zdeploy login` trên máy.
CLI chờ ~180 s rồi có thể báo "No new deployment appeared" trong khi server vẫn build: xem `zdeploy app logs -a <id>`,
đừng deploy lại ngay. Một app = một bản: deploy profile mới đè bản cũ.

App `ica-gd` để chế độ truy cập `zps`: chỉ người đăng nhập ZPS mở được, curl / trình duyệt chưa đăng nhập nhận 401 dù
deploy đúng (kiểm tra bằng `zdeploy app rlogs -a <id>`: nginx "ready for start up" + các dòng `GET /` của người mở).
Mở cho người ngoài (`zdeploy app access set`) chỉ khi user bảo.
`tools/web_export/docker/nginx.conf` không được có khối `types {}`: nó thay cả mime.types, index.html bị tải về như file.
Sửa `tools/web_export/docker/Dockerfile` thì chạy skill `trivy-prescan` cho `tools/web_export/docker` trước.
Deploy là việc ra ngoài: chỉ làm khi user bảo.
