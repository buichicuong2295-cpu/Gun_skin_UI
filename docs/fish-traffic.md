# Cá bơi trong bản thử độc lập

Ngày 26/11/2026. Người dùng báo cá bơi đè dính nhau. Nguyên nhân tái hiện được trên server QA: tất cả cá dùng orbit 107, cùng tuổi đường bơi hai giây. Mười cá vào bàn cùng lúc có đúng một vị trí; các cặp sinh thêm cũng trùng phase. Thời gian giữ cá 45 giây không theo tuổi đường bơi, nên đổi đường ngắn mà giữ cách dọn cũ sẽ tạo mục tiêu đã ra khỏi màn hình.

## Thay đổi

- Chọn trong 24 đường bơi gốc đã có trong client. Dữ liệu dự đoán được sinh từ `orbit_new.bin`, lưu checksum nguồn trong `tools/ica_skin_qa_server/protocol/fish_paths.json`. Không sửa animation, kích thước, hướng quay hoặc hình cá.
- Rải cá đầu bàn theo nhiều đường và nhiều tuổi đường khác nhau. Cá bổ sung đi từ mép, mỗi nhịp một con, tối thiểu 0,9 giây giữa nhịp; tối đa 12 cá thường và một boss.
- Chọn đường dựa trên vị trí và dự đoán tám giây tiếp theo. Tránh xuất hiện sát thân cá khác và tránh bơi cùng một chỗ kéo dài; vẫn cho giao nhau thoáng qua tự nhiên. Khi chưa có đường phù hợp, đợi nhịp sau thay vì đẩy cá đang sống sang chỗ khác.
- Gọi boss nhiều lần giữ một boss đang có. Boss tiếp theo xuất hiện khi boss trước đã bị hạ hoặc hết đường.
- Dọn cá đúng lúc hết đường. Snapshot không còn chứa mục tiêu đã bơi xong. Bàn đã trống người được bắt đầu lại khi có người trở lại.
- Giữ phần trăm giây trong packet xuất hiện, theo định dạng client sẵn có. Dùng đồng hồ sóng đã trừ thời gian đóng băng; không dịch thời điểm xuất hiện của từng cá khi băng bắt đầu/kết thúc. Người vào giữa lúc băng nhận đúng thời gian còn lại.

Server dùng các ID đường bơi gốc, vì vậy không cần tải thêm art cho phần cá. Nếu binary đường bơi đổi, chạy `node tools/ica_skin_qa_server/build-fish-paths.mjs` để sinh lại dữ liệu dự đoán. Docker đóng gói JSON qua thư mục protocol hiện có.

## Bằng chứng

Bốn bài kiểm tra traffic xác minh dữ liệu trùng tọa độ gốc, tái hiện cụm mười cá cũ, mô phỏng sáu chuỗi ngẫu nhiên trong tổng 720 giây với 606 cá, mật độ/mục tiêu hết hạn, đóng/thả băng, người vào giữa lúc băng và nạp cá lại khi có người mới vào bàn chung. Người mới chỉ nhận một snapshot đầu bàn, người đang chơi nhận cá bổ sung đúng một lần. Thời gian gần nhau dưới 35 px tối đa một giây; mỗi mẫu có ít nhất bốn tâm cá trên bàn. Đây là kiểm tra hiện tượng bơi dính kéo dài, không phải cấm mọi giao cắt/che nhau giữa hình cá.

Client Godot headless nhận packet thật từ server riêng, xác nhận ít nhất sáu đường khác nhau ở đầu bàn, các vị trí hữu hạn và cá thật di chuyển. Không đọc hay chụp màn hình người dùng. Bộ kiểm tra cũ về item, thưởng boss và năm bộ skin vẫn chạy cùng.
