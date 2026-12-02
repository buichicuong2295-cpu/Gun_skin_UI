# Bộ sưu tập theo dòng skin

26/11/2026. Người dùng yêu cầu danh sách dễ quản lý, chỉ cần tên skin, dòng, hình minh họa và màu slot theo dòng.

Danh sách nay là một trang cuộn có năm nhóm theo thứ tự Thường, Hiếm, Siêu hiếm, Huyền thoại, Hàng hiệu. Tên dòng và biểu tượng nằm ở đầu nhóm. Mỗi nhóm có lưới ba cột; mỗi ô chỉ có ảnh và tên skin, không lặp tên bộ hoặc trạng thái sở hữu. Màu slot lấy từ GUN_SKIN_TIERS, cùng màu với phím dòng bên dưới. Ảnh giữ nguyên màu kể cả khi chưa sở hữu.

Các phím dòng bên dưới chuyển thành nút nhảy tới nhóm, không lọc ẩn các nhóm khác. Danh sách giữ đủ 21 skin của năm bộ đang thử, không tạo thêm skin hoặc thay thứ hạng. Bấm ô vẫn mở màn chi tiết/Trang bị cũ và không tiêu ngọc. Không đổi điều kiện ghép, nhận, trang bị, Spine hay dữ liệu sở hữu.

Nội dung chỉ dựng lần đầu khi mở bộ sưu tập để không tải thêm hình trong các luồng khác. Tạm ẩn hướng dẫn chạm trong màn này để không che danh sách. Nút CHEAT nổi vẫn hiện; kéo sang chỗ khác khi nó che phần cần dùng.

Xem trực tiếp trong cùng tab bằng `http://127.0.0.1:8789/?skin-collection=1`. Tham số này chỉ chọn màn xem và tắt hướng dẫn trong phiên xem, không cấp vật phẩm hoặc sửa tiến độ. URL thường vẫn vào sảnh.

Kiểm tra danh sách thật: đủ 21 skin, mỗi skin xuất hiện đúng một nhóm, nhóm tăng dần, màu slot và ảnh không phụ thuộc sở hữu; tên không bị cắt và không cuộn ngang ở ba tỷ lệ điện thoại; các phím nhảy đúng vị trí; bấm ô mở chi tiết cũ; ví ngọc giữ nguyên.

Bổ sung nhận diện sở hữu: góc trên trái mỗi ô dùng StatusBadge sẵn có của bàn ghép, dấu tích xanh khi owns_variant trả về đúng và biểu tượng khóa khi chưa nhận. Không giảm màu ảnh hoặc đổi màu theo dòng. Chú giải ngắn nằm dưới tiêu đề chung; từng ô vẫn chỉ giữ tên skin. Tooltip bổ sung trạng thái. Badge nghe progress.changed và ngắt kết nối khi ô thoát cây, nên nhận skin cập nhật ngay cả khi danh sách đã dựng; đủ mảnh nhưng chưa nhận vẫn khóa.
