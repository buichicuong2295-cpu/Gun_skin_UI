---
name: prototype-server
description: Cách dựng prototype iCá trên Godot có server riêng (chơi chung nhiều người, lưu tiến trình, bảng xếp hạng…) và đưa lên web *.zingplay.dev cho team chơi thử. Gồm nguyên tắc bắt buộc, các câu hỏi để chọn kiến trúc, stack gợi ý và các bẫy đã gặp ở prototype trước (Song Ngư, Tô Cá). Dùng khi user nói "làm prototype", "prototype có server", "minigame chơi chung", "cần lưu tiến trình cho prototype", "dựng server cho tính năng mới", "đưa prototype lên web cho mọi người chơi thử".
---

# Prototype có server riêng

Skill này có ba tầng, đọc đúng tầng:

- **Nguyên tắc** (mục 1): luôn giữ, bất kể stack.
- **Quyết định** (mục 2): hỏi user hoặc tự chọn theo nhu cầu prototype. Không có đáp án mặc định bắt buộc.
- **Gợi ý và bẫy** (mục 3–5): những gì Song Ngư và Tô Cá đã dùng và đã vấp. Dùng lại nếu hợp; chọn khác thì cứ chọn,
  chỉ cần biết bẫy tương ứng. Bẫy chỉ áp khi dùng đúng công nghệ đó.

Code tham khảo (đọc bằng `git show origin/prototype/<nhánh>:<đường dẫn>`):

| | Song Ngư — minigame đứng riêng | Tô Cá — tính năng gắn vào game |
|---|---|---|
| Nhánh | `origin/prototype/song-ngu` | `origin/prototype/to-ca` |
| Server | `tools/song_ngu_server/` (realtime WS) | `tools/to_ca_server/` (HTTP API + ảnh) |
| GDD | `docs/song-ngu-gdd.md` | `docs/to-ca-gdd.md` |
| Web | https://ica-song-ngu.zingplay.dev | https://to-ca.zingplay.dev |

## 1. Nguyên tắc

- **Không đụng server game.** Prototype có server của riêng nó, deploy riêng.
- **Một nhánh `prototype/<ten>`** tạo từ `main`.
- **GDD ngắn trước khi code** (`docs/<ten>-gdd.md`): luật chơi, giao thức client–server, định danh, dữ liệu lưu, rủi
  ro chấp nhận. Ngắn thôi, nhưng phải có, vì user/PO duyệt hướng ở đây.
- **Không làm hỏng game thật.** Code gắn vào game phải tắt hẳn (không nút, không request) khi chưa cấu hình server
  prototype; build thường của game chạy như cũ. Hook vào code game càng ít càng tốt, đánh dấu tên prototype.
- **Server không tin client.** Validate mọi input ở server (kiểu, kích thước, định dạng file). Định danh chỉ tin nguồn
  client không giả được; cái gì client tự khai được thì ghi rõ rủi ro trong GDD.
- **Dữ liệu sống qua redeploy.** Lưu trên volume; đổi schema theo kiểu chỉ thêm để dữ liệu cũ vẫn mở được.
- **Deploy là việc ra ngoài: chỉ chạy khi user bảo.**

## 2. Quyết định cần chốt

Hỏi user những gì chưa rõ, đề xuất kèm lý do:

1. **Vào game hay đứng riêng?** Cần login, sảnh, dữ liệu người chơi thật → gắn vào game. Chỉ thử một cơ chế → đứng
   riêng (nhẹ, không phụ thuộc server game, bản web nhỏ). Không chắc thì nghiêng về đứng riêng.
2. **Realtime hay request/response?** Nhiều người cùng thấy nhau ngay → WebSocket (hoặc tương đương). Lưu/đọc theo
   lượt → HTTP là đủ, đơn giản hơn nhiều.
3. **Định danh là gì?** Các lựa chọn đã dùng: SSO ZingPlay qua proxy (đứng riêng), `userId` game (gắn vào game),
   guest id lưu ở client (chạy local). Có thể cần cả hai.
4. **Lưu gì, bao lâu?** Không cần lưu thì khỏi DB. Cần lưu thì chọn thứ đơn giản nhất đủ dùng.
5. **Stack server.** Mặc định gợi ý ở mục 3 vì đã chạy được với zdeploy và có test; đổi sang stack khác nếu team/user
   quen hơn hoặc prototype cần thứ khác.

## 3. Server — gợi ý

Đặt ở `tools/<ten>_server/` (thêm `.gdignore` để Godot không import `node_modules` hay tương đương).

**Những gì client và nền tảng cần ở server** (giữ dù đổi stack):

- endpoint health (vd `/healthz`) để kiểm sau deploy;
- API của prototype dưới một prefix (vd `/api/*`), lỗi trả JSON;
- phục vụ luôn bản web Godot cùng domain, để khỏi lo CORS và client web chỉ cần `location.origin`;
- cấu hình qua biến môi trường: cổng, thư mục dữ liệu (local vs volume trong image);
- test chạy được không cần mạng thật; logic phụ thuộc thời gian nhận clock tiêm vào.

**Stack Song Ngư/Tô Cá đã dùng** (không bắt buộc): Node 24 chạy TypeScript trực tiếp (type stripping, không bước
build), `hono` + `@hono/node-server`, `ws` cho realtime, `node:sqlite` (WAL, `busy_timeout`), `node --test` gọi thẳng
`app.request`. Một instance, state trong RAM + SQLite trên volume. Cổng đã chiếm: 8787 (Song Ngư), 8788 (Tô Cá).

**Bẫy đã gặp:**

- *Phục vụ file `.gz` có sẵn:* request có header `Range` phải nhận byte gốc, vì pck_delta cập nhật `.pck` theo khối.
- *Chưa có bản web:* `/` nên trả trang "server đang chạy", 404 trơn làm người thử tưởng deploy hỏng.
- *SQLite/DB nhúng:* thêm cột về sau bằng `ALTER TABLE` lúc mở DB, để `.db` cũ trên volume không vỡ.
- *Định danh SSO qua header* (`x-auth-request-email` / `x-forwarded-email` / `x-auth-request-user`): chỉ tin được khi
  app zdeploy để access mode `zps` (proxy ghi đè header). Guest id: kiểm định dạng (vd regex uuid v4) để client không
  tự xưng là tài khoản SSO.
- *Định danh userId game qua header:* tên server game cũng là một phần khóa (uid giữa các server game có thể trùng).
  Header HTTP là Latin-1, tên tiếng Việt phải percent-encode. Session key nếu lưu thì lưu hash.
- *WebSocket từ trình duyệt* không gửi được header tùy ý: định danh phải đi qua query hoặc message đầu.
- *Realtime:* cho mỗi frame mang đủ trạng thái cần vẽ (client reconnect hoặc tab nền đọc dồn một lô thì chỉ cần frame
  cuối). Có ping/pong để dọn kết nối chết. Nếu chỉ cho một phiên mỗi tài khoản: báo tab cũ trước khi đóng bằng close
  code riêng. Tách logic phòng khỏi lớp socket để test.
- *Dockerfile Node:* `apk upgrade`; xóa npm/npx/yarn sau `npm ci --omit=dev` **trong cùng layer**, không thì CVE của
  npm làm đỏ tab Security của portal. Chạy skill `trivy-prescan` trước deploy, stack nào cũng vậy.
- *`.dockerignore`:* đừng loại thư mục chứa bản web (image phải mang nó). `.gitignore` thì loại bản web build ra, dữ
  liệu local, `.zdeploy.yml`.

## 4. Client Godot — gợi ý

Code ở `scripts/<ten>/` (hoặc `scripts/minigame/<ten>/`), asset ở `assets/prototype/<ten>/`. Tách model/logic khỏi
node để unit test (`tests/unit/<ten>/`), lớp mạng có chỗ thay request cho test.

**URL server:** nên cho ghi đè theo thứ tự cờ dòng lệnh → `config_env.json` → bản web dùng `location.origin` → mặc
định (minigame: localhost; gắn vào game: rỗng = tắt, theo nguyên tắc ở mục 1).

**Đứng riêng:** một scene boot mở thẳng minigame (không login, không loading game), tắt `DebugOverlay`. Script chạy
local nhiều cửa sổ giúp thử nhanh chơi chung — xem `tools/run_minigame.ps1` trên nhánh Song Ngư (tự bật server, guest
id cố định theo cửa sổ, xếp cửa sổ cạnh nhau, tùy chọn sim_ctl).

**Gắn vào game:** lối vào là nút ở sảnh (vd gọi từ `LobbyLayer.loadEvents`), chỉ hiện khi bật. Thông tin người chơi
lấy từ `LobbyModule.getInstance().getMyUserInfo()`, session từ `LoginNetworkManager.getInstance().sessionKey`. Lỗi mạng
không được chặn game; cache cục bộ nếu cần xem offline. Ghi đường vào màn và node quan trọng vào
`docs/auto-flow/<ten>.md` (skill `gd-ui-test`). Một scene test mở thẳng tính năng không cần login giúp thử bản web
headless.

**Bẫy đã gặp:**

- *`WebSocketPeer` trên Windows:* cổng bị từ chối làm socket kẹt CONNECTING rất lâu — tự đặt timeout connect.
- *Godot bỏ frame đến cùng lúc close:* muốn biết bị "kick" thì xem cả close code, không chỉ message.
- *Đọc hết frame còn lại cả lúc đang đóng;* reconnect có backoff.
- *Web https* thì phải dùng `wss://`.
- *Avatar team* (đứng riêng, SSO): ảnh nhỏ theo tên tài khoản trong `assets/prototype/<ten>/avatars/`, có fallback khi
  thiếu ảnh. Ảnh Telegram của team: hỏi user hoặc chép từ prototype cũ.

## 5. Lên web

Dùng skill `zdeploy` (Dockerfile → CLI mode) và `web-export` (profile chỉ pack phần prototype dùng). Cần chốt khi tạo
app: domain `<ten>.zingplay.dev`, access mode (`zps` nếu dựa vào header SSO), volume cho dữ liệu.

Nên gom thành một script `deploy.ps1` trong thư mục server (mẫu: `tools/to_ca_server/deploy.ps1` trên nhánh Tô Cá):
kiểm nhánh → export web → chép vào thư mục server phục vụ → chỉnh `index.html` (title, màn tải) → nén → test + trivy
→ deploy; có cờ bỏ export / dừng trước deploy để chạy thử local.

**Bẫy đã gặp:**

- *Commit trước khi export*, không thì `version.txt` ghi "uncommitted changes".
- *Minigame đứng riêng:* export cần scene boot làm main scene — đổi tạm `run/main_scene` rồi trả lại trong `finally`
  (hoặc dùng `-Scene` của `export.ps1` nếu có).
- *Sửa `index.html`:* chỉ thêm style/div/script, không đụng script khởi động (pck_delta đã sửa phần đó); kiểm mỗi chỗ
  thay thế khớp đúng một lần.
- *PowerShell 5.1* coi dòng stderr của lệnh ngoài là lỗi khi `$ErrorActionPreference = "Stop"` — gọi qua
  `Start-Process cmd /c` hoặc tương đương. File `.ps1` có tiếng Việt lưu UTF-8 **có BOM**.
- *Gắn vào game:* relay game dev cũng nằm sau SSO, nên trình duyệt headless không login được; thử bằng trình duyệt
  thật đã vào SSO. Game native không qua SSO nên chỉ nối được server local.

Sau deploy kiểm endpoint health và `/version.txt`.

## 6. Kiểm trước khi báo xong

- Test server (+ typecheck nếu có) và unit test GDScript cho model / lớp mạng.
- Chạy thật: chơi chung thì mở ≥ 2 client thấy nhau; có lưu thì mở lại thấy dữ liệu còn. Gắn vào game thì dùng skill
  `gd-ui-test` đi đúng đường vào tính năng.
- Bản web chạy local qua server (trước khi deploy): tải được và nối được server.