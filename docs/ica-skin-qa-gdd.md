# ICA Skin QA: bản thử độc lập

## Mục tiêu

Team mở đường dẫn, vào bằng hồ sơ khách tự động và thử vòng chơi bắn cá, săn boss, thu thập ngọc, ghép/mua/trang bị skin. Giữ art, giao diện và animation mới nhất từ bản làm việc hiện tại. Không kết nối, đọc dữ liệu hoặc gửi yêu cầu tới server game ICA, dev, sandbox hay live.

## Phạm vi và trải nghiệm

- Dùng client Godot hiện có để giữ giao diện, Spine, animation bắn đạn và luồng skin.
- Server QA riêng thay thế kết nối game ở bản prototype, có phòng chơi chung tối đa 4 người và tự tạo phòng mới khi đầy.
- Hồ sơ khách tự tạo. Không bắt nhập tài khoản hoặc ID game. Việc giữ/bỏ cổng VNG của nền tảng chờ lựa chọn người dùng và quyền nền tảng.
- Có nút TEST trong bản QA: thêm vàng/ngọc thử, cấp súng gốc thuộc năm bộ để thử, gọi boss. Không có thanh toán thật.
- Giá trị tiền, phần thưởng và tỷ lệ bắn cá trên server QA là mô phỏng phục vụ test chức năng, không phải kết quả kiểm định cân bằng kinh tế production.
- Phạm vi nghiệm thu là bắn cá/boss, tài nguyên và cùng một màn ghép, nhận, trang bị skin. Giữ cả năm bộ có skin. Các minigame, nạp tiền thật, mạng xã hội, sảnh và sự kiện phụ không được khởi tạo trong bản thử. Chi tiết trải nghiệm mới ở `docs/skin-test-ui-v2.md`.

## Giao thức và dữ liệu

- HTTPS cùng domain phục vụ file Godot và API `/api/qa/*`; WebSocket `/prototype-socket` phục vụ giao thức game.
- Giữ định dạng packet client hiện có để tái sử dụng luồng giao diện. Server chỉ hỗ trợ các command cần cho vòng chơi QA và từ chối dữ liệu không hợp lệ.
- Server cấp session khách ngẫu nhiên qua cookie HttpOnly; client không được tự chọn quyền hoặc số dư bằng userId trong packet.
- SQLite lưu hồ sơ, ví và vật phẩm QA trên volume `/data`; migration chỉ bổ sung, mở lại sau redeploy còn dữ liệu.
- Phòng/cá/boss hoạt động trong RAM; sau reconnect client nhận snapshot đầy đủ. Vàng và vật phẩm được xử lý trên server; bắn, nhận thưởng và mua đồ là giao dịch kiểm tra số dư.
- Tiến độ ghép/biến thể skin hiện có vẫn dùng hồ sơ trình duyệt riêng của bản QA. Cheat cấp ngọc có chủ đích để thử luồng này. Đây không phải chứng nhận quyền sở hữu ở game thật.

## Cách ly

Tạo nhánh `prototype/ica-skin-qa` từ main trong worktree riêng, mang các thay đổi art/skin hiện có vào bản sao. Không checkout, reset hoặc sửa bản game đang làm việc. Chỉ bật hook khi có `PrototypeServer`; bản thường không đổi hành vi. Không có relay/proxy tới bất kỳ server ICA nào trong image QA.

## Kiểm tra trước khi chia sẻ

Test độc lập cho codec, ví, cửa hàng, session và luật phòng. Hai browser session cùng phòng thấy nhau và cá/boss đồng bộ. Hồ sơ tồn tại sau restart. Vào không cần nhập ID, CHEAT tăng tài nguyên, mua/trang bị skin rồi thấy skin và animation trong bàn. Kiểm tra không có request tới host dev/sandbox/live, health và version của bản web sau deploy.

## Rủi ro chấp nhận cho QA

Cheat không giới hạn theo giá trị tiền thật; danh tính khách không đại diện nhân viên. Mất cookie có thể tạo hồ sơ mới. Tiến độ skin cục bộ có thể bị người thử sửa; không ảnh hưởng dữ liệu game thật. Chỉ dùng dữ liệu mô phỏng và không đưa thông tin tài khoản production vào server QA.
