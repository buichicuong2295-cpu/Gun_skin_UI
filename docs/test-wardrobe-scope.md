# Phạm vi Túi đồ trang phục khi test

Ngày 26/11/2026. Theo danh sách người dùng, phần trang bị trong Túi đồ prototype chỉ hiển thị năm súng/trang phục gốc, theo thứ tự:

| Tên trong Túi đồ | Bộ skin hiện có | ID gốc |
| --- | --- | --- |
| Vịt Vàng | Vịt Vàng | 30093 |
| Thần Kiếm | Thần Kiếm | 30050 |
| Ca Sĩ Nhí | Ca Sĩ Nhí | 31017, tương thích 30081 |
| Thần Bài | Kẻ Lật Kèo | 20992 |
| Rồng Lửa | Rồng Toothless | 20997 |

ID đọc từ `protocol/skin_test_catalog.json`, cùng nguồn dữ liệu năm bộ của backend. Giữ tên bản địa hóa của game; không đổi tên các bộ biến thể. Mỗi bộ hiển thị đúng một thẻ. Ưu tiên ID đang trang bị, tiếp theo ID đã sở hữu, sau đó ID chuẩn. Ca Sĩ Nhí bản cũ không bị lặp thành hai thẻ và vẫn trang bị được.

Cả thẻ đã sở hữu và chưa sở hữu trong phạm vi đều hiện. Các trang phục không thuộc test không hiện. Tab Cánh/Khung/Đạn/Ngọc/Khiên ẩn khỏi danh sách trang bị thử; chạm slot trống của chúng không làm mất danh sách năm súng. Giữ màn thử súng, túi item hỗ trợ, Trang bị, animation và hệ thống skin hiện có. Chỉ lọc giao diện prototype, không xóa cấu hình hoặc tiến độ các vật phẩm khác.

Kiểm tra mở Túi đồ thật trước/sau khi cấp súng gốc, danh sách và số thẻ, tab khả dụng, alias Ca Sĩ Nhí chỉ hiện một thẻ. Các luồng nhận và trang bị cả năm bộ vẫn được kiểm tra trong cùng phiên headless.
