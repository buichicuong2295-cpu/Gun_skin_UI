# Bộ sưu tập theo dòng skin

26/11/2026. Người dùng yêu cầu danh sách dễ quản lý, chỉ cần tên skin, dòng, hình minh họa và màu slot theo dòng.

Danh sách nay là một trang cuộn có năm nhóm theo thứ tự Thường, Hiếm, Siêu hiếm, Huyền thoại, Hàng hiệu. Tên dòng và biểu tượng nằm ở đầu nhóm. Mỗi nhóm có lưới ba cột; mỗi ô chỉ có ảnh và tên skin, không lặp tên bộ hoặc trạng thái sở hữu. Màu slot lấy từ SKIN_LINE_COLORS theo cùng thứ tự GUN_SKIN_TIERS, cùng màu với phím dòng bên dưới. Ảnh giữ nguyên màu kể cả khi chưa sở hữu.

Theo mẫu màu tiếp theo của người dùng, slot và banner chuyển sang mảng màu đậm, viền đen khoảng 4–5 pixel khi render và chân đổ bóng đen. Bảng SKIN_LINE_COLORS giữ cùng thứ tự dòng: xanh lá, xanh dương, hồng đỏ, vàng và tím. Nền danh sách tối phẳng; bỏ bóng kính và vân nền trên các ô. Tên skin trắng viền đen nổi nhất; caption tối làm lớp phụ. Tên dòng đặt ở đầu nhóm, không lặp trong từng ô. Banner các bộ và từng biến thể cũng dùng viền đen, phần chữ tối hơn phía trái và hình nổi hơn phía phải; kích thước và hành vi nút Nâng cấp giữ nguyên.

Các phím dòng bên dưới chuyển thành nút nhảy tới nhóm, không lọc ẩn các nhóm khác. Danh sách giữ đủ 21 skin của năm bộ đang thử, không tạo thêm skin hoặc thay thứ hạng. Bấm ô vẫn mở màn chi tiết/Trang bị cũ và không tiêu ngọc. Không đổi điều kiện ghép, nhận, trang bị, Spine hay dữ liệu sở hữu.

Góp ý tiếp: độ bão hòa màu nền banner/slot giảm 10% qua `color_saturation = 0.9`, không giảm sáng hoặc đổi màu ảnh skin. Shader `portrait_ink.gdshader` và material dùng chung `portrait_ink.tres` vẽ viền đen 3 pixel hiển thị quanh các hình nhân vật trong banner và ô bộ sưu tập. Mở rộng vùng vẽ và lấy mẫu alpha ngoài ảnh để viền nằm phía ngoài, không tô lên phần ảnh đục. Giữ tint qua varying để không nhân texture hai lần. Dùng biến đổi canvas và đạo hàm UV để độ dày không lệ thuộc kích thước PNG hoặc mức phóng khi hover. Chừa thêm khoảng ngang trong vùng banner cho nét viền. Không sửa ảnh gốc hoặc Spine. Tham chiếu: [Godot CanvasItem shaders](https://docs.godotengine.org/en/stable/tutorials/shaders/shader_reference/canvas_item_shader.html).

Nội dung chỉ dựng lần đầu khi mở bộ sưu tập để không tải thêm hình trong các luồng khác. Tạm ẩn hướng dẫn chạm và nút CHEAT nổi trong màn này để không che danh sách; nút test trở lại khi đóng.

Xem trực tiếp trong cùng tab bằng `http://127.0.0.1:8789/?skin-collection=1`. Tham số này chỉ chọn màn xem và tắt hướng dẫn trong phiên xem, không cấp vật phẩm hoặc sửa tiến độ. URL thường vẫn vào sảnh.

Kiểm tra danh sách thật: đủ 21 skin, mỗi skin xuất hiện đúng một nhóm, nhóm tăng dần, màu slot và ảnh không phụ thuộc sở hữu; tên không bị cắt và không cuộn ngang ở ba tỷ lệ điện thoại; các phím nhảy đúng vị trí; bấm ô mở chi tiết cũ; ví ngọc giữ nguyên.
