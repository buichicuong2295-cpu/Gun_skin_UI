# Chuẩn bị tài nguyên để test skin

Ngày 26/11/2026. Theo phản hồi người dùng: bảng Mua nhanh trống và thiếu nguyên liệu săn boss. Chỉ bổ sung trong prototype độc lập, không nối ICA dev/live và không sửa kinh tế game gốc.

## Thao tác

1. Bấm CHEAT → CHUẨN BỊ TEST ĐẦY ĐỦ. Cấp thêm 1.000.000 vàng, 5.000 vỏ sò, 50 mỗi loại item trong thanh hỗ trợ, năm súng gốc và 1.000 Ngọc Trai Đen. Không tự nhận hay trang bị skin biến thể.
2. Vào bàn, bấm dấu + để Mua nhanh. Bảng gốc hiển thị Khóa mục tiêu, Tăng tốc, Đóng băng và Giải băng. Mua bằng vỏ sò; item bay về thanh dùng trong bàn. Nhấn giữ vẫn mua nhiều theo cơ chế gốc.
3. CHEAT → GỌI BOSS TRONG BÀN. Có thể bắn bình thường bằng ngân sách vàng đã cấp, hoặc chọn HẠ BOSS THỬ để kiểm tra thưởng. Nút hạ boss chỉ tác động boss đang có và dùng luồng nhận thưởng cũ. Bấm lại khi không có boss không được cộng thưởng.
4. Mở Trang phục, chọn bộ/skin → ghép → nhận → Trang bị → vào bàn. Súng gốc đã cấp đáp ứng điều kiện nhận/trang bị; tiến độ và điều kiện đủ bộ Hàng Hiệu giữ nguyên.
5. Hết tài nguyên: dùng nút +VÀNG, +NGỌC hoặc +VỎ SÒ & ITEM trong CHEAT. Ngay từ bàn ghép cũng có thể bấm Kiếm/Đổi ngọc → TÀI NGUYÊN TEST để mở menu này.

Menu test dùng vùng cuộn để tất cả nút vẫn truy cập được trên điện thoại. Trạng thái trả về ở đầu menu. Không tự reset ví, tệp tiến độ hay các skin đã nhận.

## Dữ liệu và điều kiện

Server độc lập trước đây chưa xử lý command cửa hàng 1165/1122, nên popup không có hàng. Nay trả danh sách bốn item và thực hiện giao dịch có kiểm tra giá, số dư, số lượng 1–200. Vỏ sò được lưu vào SQLite bằng migration thêm cột, giữ nguyên các cột cũ. Hồ sơ mới và hồ sơ cũ lần đầu có ví vỏ sò thử 1.000; khởi động lại không tự nạp thêm. Vàng và ngọc cũ được giữ.

Giá/duration dưới đây là cấu hình QA để thử chức năng, không phải cân bằng production:

| Item | Vỏ sò/lượt mua | Hiệu lực | Hồi chiêu |
| --- | ---: | ---: | ---: |
| Khóa mục tiêu | 20 | 15 giây | 2 giây |
| Tăng tốc | 20 | 15 giây | 2 giây |
| Đóng băng | 30 | 8 giây | 3 giây |
| Giải băng | 10 | 1 giây | 2 giây |

Tăng tốc dùng ngân sách mỗi phát gấp đôi theo client. Vật phẩm chỉ dùng trong bàn, phải có số lượng và hết hồi chiêu. Giải băng cần bàn đang đóng băng. Gửi lặp kích hoạt trong thời gian đang dùng không trừ thêm. Các hiệu ứng dùng animation và handler gốc; server gửi kết thúc hiệu lực. Rời bàn giải phóng trạng thái, không bỏ lại bàn bị đóng băng. Consumable được hiện trong túi đồ nhưng không được gửi như trang bị súng.

## Kiểm tra

Node kiểm tra migration từ bảng players cũ, giữ vàng/trang bị/vật phẩm ẩn, mua thành công/thất bại, trừ đúng vỏ sò, lưu qua restart, không trang bị consumable, không dùng trùng, thời gian hiệu lực, Tăng tốc trừ đúng tiền bắn, rời bàn khi đóng băng, gọi/hạ boss và không trả thưởng hai lần. Bộ kiểm tra backend có tám bài.

Headless chạy đúng dấu + trong phòng, mua bằng nút thật, kiểm tra item vào thanh và trừ đúng tiền, bấm nút chuẩn bị test thật, kích hoạt Khóa mục tiêu/Đóng băng/Giải băng, hạ boss thử rồi nhận ngọc bằng luồng cũ. Các luồng ghép, nhận và Trang bị của năm bộ vẫn chạy. Mỗi lần chạy dùng cổng mạng và thư mục dữ liệu riêng; xác nhận log server do lần chạy đó tạo trước khi kết nối, tránh vô tình kiểm tra một server cũ. Không đọc/chụp màn hình người dùng.
