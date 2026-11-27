# Tiếp tục dự án ICA

Đã lưu ngày 27/11/2026, múi giờ Asia/Bangkok.

## Bản đang dùng

- Checkout: `ICA-Independent-Playtest`, nhánh `prototype/ica-skin-qa`.
- Mã nguồn giao diện cuối: `80cec41e8140`.
- Bản web: `classic-restored-80cec41e8140-20261127061609`.
- Mở bàn ghép: `http://127.0.0.1:8789/?skin-seal=1`.
- Mở bộ sưu tập: `http://127.0.0.1:8789/?skin-collection=1`.
- Bản web phục vụ tại `tools/ica_skin_qa_server/public`; bản xuất tại `build/web/full`.
- Cập nhật mới chỉ ở máy này, chưa đưa lên link của team.

## Những thay đổi đã giữ

- Giữ phong cách cũ. Người dùng đã bỏ phong cách màu đậm, viền đen và viền nhân vật 3px.
- Bộ sưu tập đủ 21 skin, chia theo 5 dòng tăng dần; mỗi ô có hình và tên.
- Dấu tích xanh ở góc ô là đã sở hữu, khóa là chưa nhận. Tự cập nhật sau khi nhận skin.
- Thanh đủ 9/9 có quầng sáng xanh và vệt sáng lướt liên tục. Mở lại skin đã nhận vẫn sáng; bảng chưa đủ mảnh và mốc hàng hiệu không sáng nhầm.
- Nút hành động bàn ghép, gồm XEM / TRANG BỊ, dùng art vàng gốc của game, giữ góc bo khi kéo giãn, chữ căn giữa và có phản hồi nhấn/rê chuột/focus.
- Giữ các luồng ghép, nhận, trang bị, Spine, màu đạn và 5 bộ đang test.
- Server prototype độc lập, không kết nối server dev/live ICA. Giữ sửa lỗi gói bắn đến muộn sau khi rời bàn.

## Kiểm tra cuối

- 3.817 kiểm tra luồng game đạt.
- Đủ 533 tài nguyên tham chiếu trong gói web.
- 11 file HTTP, gzip và byte range đạt.
- Trình duyệt test riêng mở bàn ghép thành công, nhận 14 gói game, không có lỗi hoặc request thất bại, chỉ truy cập localhost.
- Đã tải lại đúng tab game hiện có, không tạo tab mới hoặc chụp màn hình.
- Bản web trước vẫn giữ ở `qa_logs/web-backup-20261127061609`.

## Khi làm tiếp

Đọc `docs/ICA-QA-STATUS.md` để xem lịch sử chi tiết. Kiểm tra `/healthz` trước khi khởi động server để tránh chạy trùng cổng. Nếu server đã tắt, chạy `src/server.js` trong `tools/ica_skin_qa_server` với `HOST=127.0.0.1`, `PORT=8789`, `DATA_DIR` trỏ đến thư mục `data` hiện có của server. Không xóa hoặc thay `data/qa.sqlite`, tiến độ skin hay dữ liệu trình duyệt.

Tiếp tục trên cùng tab đang mở. Người dùng không muốn quét/chụp màn hình máy hoặc mở thêm tab. Chờ góp ý tiếp theo; không còn thay đổi đã yêu cầu nào chưa hoàn thành trong phiên này.
