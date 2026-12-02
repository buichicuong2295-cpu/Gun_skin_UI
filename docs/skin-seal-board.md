# Bàn ghép phong ấn

Tiêu đề dùng **NGỌC HÓA TRANG PHỤC**, bốn chữ theo yêu cầu có “ngọc” và chủ đề đổi trang phục. Theo góp ý tiếp, `card_ui/title-ngoc-hoa-text-only.png` chỉ giữ chữ vàng viền tím, không có áo hay trang trí phía sau; AtlasTexture `.tres` lấy vùng chữ để hiển thị rõ. Các bản trước được giữ để có thể phục hồi. Tạo bằng công cụ image_gen tích hợp, prompt và nguồn lưu trong `docs/skin-title-art.md`.

Thanh tiến độ Hàng Hiệu nay chia thành từng mốc có hình skin riêng: ba skin cần thu và Hàng Hiệu là bốn mốc. Bộ Rồng có bốn skin cần thu nên giữ đúng năm mốc. Mốc đã nhận có dấu tích và nền xanh; mốc chưa nhận có khóa, màu theo bậc; Hàng Hiệu đủ điều kiện nhưng chưa nhận có viền vàng. Chạm mốc mở đúng skin mà không tiêu ngọc. Kiểm tra trường hợp nhận không theo thứ tự để không tô nhầm chỉ dựa trên tổng số. Bàn ghép skin thường vẫn dùng thanh 9 mảnh cũ.

Ngày 26/11/2026. Người dùng đã chọn phương án 3 từ ba hình minh họa và yêu cầu triển khai. Hình duyệt được lưu ngoài checkout tại `../Design_Previews/2026-11-26-skin-forge/03-phong-an-suc-manh.png`.

## Phạm vi

Banner biến thể bỏ chữ “Xem chi tiết” thừa ở skin đã có; cả banner vẫn mở xem chi tiết. Nút Nâng cấp tăng khoảng 20% cả khung lẫn chữ, giữ art cũ. Phần ghi điều kiện bên cạnh được thu chiều ngang và xuống dòng để không chạm vào hình skin. Không thay thao tác ghép/trang bị.

Chỉ thay bàn ghép trong prototype độc lập. Sảnh, năm bộ skin, danh sách banner, hướng dẫn dấu hỏi, tỷ lệ, giá, bảo đảm, lưu tiến độ, nhận skin, Trang bị và Spine dùng hệ thống đang có. Bản ngoài prototype vẫn dùng bàn 3×3 cũ. Không thay liên kết team và không liên hệ server ICA dev/live.

Skin cần mở nằm giữa vòng chín ngọc. Ngọc xanh 1–3, tím 4–6 và vàng 7–9 tương ứng chính xác với chín slot cũ. Chọn ngọc chỉ thay lựa chọn và hiện giá/tỷ lệ thật; bấm GHÉP MẢNH mới gọi giao dịch cũ. Thiếu ngọc mở bảng kiếm/đổi hiện có. Trong lúc ghép, hiệu ứng ngọc trai và ánh sáng vàng cũ tiếp tục chạy; xong trở về vòng phong ấn. Thành công làm sáng viên đã chọn, giữ dấu tích và nối luồng sáng tới skin. Trượt không mở mảnh và vẫn áp dụng bảo đảm theo dữ liệu gốc.

Đủ chín mảnh dùng popup nhận thưởng cũ. Sau khi nhận, nút chính mở màn Trang bị cũ. Hàng Hiệu tiếp tục yêu cầu đủ bốn skin Rồng hoặc ba skin của từng bộ khác; không được ghép trực tiếp. Thanh tiến độ Hàng Hiệu hiển thị số skin đã thu thay vì báo thiếu chín mảnh.

Màn Hàng Hiệu có layout riêng: phần thưởng lớn ở trên, tiến độ bộ sưu tập, rồi khung điều kiện tím đậm viền vàng với chữ lớn “THU ĐỦ 3/4 SKIN DƯỚI ĐỂ MỞ KHÓA”. Theo góp ý tiếp, thẻ chỉ hiện hình skin lớn, bỏ tên và chữ trạng thái: ô đã sở hữu màu xanh lá, ô còn thiếu màu tím. Tooltip và tên trợ năng vẫn mô tả trạng thái. Chạm thẻ vào đúng bàn ghép, không tiêu ngọc. Không hiện vòng chín ngọc, giá ghép hay lời nhắc chạm ngọc trên màn này. Nút chính GHÉP SKIN CÒN THIẾU dùng art vàng SHOP_BUY có sẵn, rộng hơn với chữ 30 và phản hồi nhấn; đưa tới skin chưa nhận. Đủ bộ vẫn dùng Nhận thưởng và Trang bị hiện có. Bàn ghép các skin trước giữ nguyên.

Nút CHEAT nổi luôn hiện ở mọi màn hình, kể cả bàn ghép; khi nó che phần cần dùng thì kéo sang chỗ khác (vị trí được nhớ). Các công cụ thử còn ở sảnh. Hướng dẫn chạm bám viên ngọc và nút Ghép thật, vẫn cho bỏ qua và xem lại.

## Cấu trúc

- `seal_board.gd`: widget vòng ngọc, Container xếp chín nút, hình skin giữa, trạng thái khóa/tích, luồng sáng và phản hồi mở ngọc. Không gọi ví hay ghi tiến độ.
- `seal_gem.gdshader`: đổi màu lòng ngọc, giữ viền vàng và trang trí.
- `seal_preview.gdshader`: hình skin bớt bão hòa lúc chưa mở, rõ màu dần theo số mảnh.
- `card_demo.gd`: nối widget vào Progress và các hiệu ứng/popup hiện có; không thay Progress.
- `prototype_qa.gd`: đường dẫn xem riêng và ẩn/hiện nút test theo vòng đời bàn ghép.

Viên ngọc mới `card_ui/seal_jewel.png` được tạo bằng image_gen tích hợp từ mẫu duyệt, rồi chỉnh theo góp ý tiếp: bỏ ngọc hồng và cụm trang trí trên đỉnh, giữ một viên ngọc chính với viền vàng và cánh vàng bên dưới. Nền alpha, không chữ, số hoặc khóa trong texture. Số, dấu tích, khóa và ngọc trai chọn được vẽ trong game. Không sửa tranh skin.

Prompt chỉnh cuối: "Edit target: the attached transparent mobile fantasy game jewel medallion asset. Make one precise removal: delete the entire small pink diamond ornament and its two small gold leaves at the very top. Reconstruct the clean uninterrupted smooth gold circular bezel behind the removed ornament. Keep ONLY the one large round emerald-green faceted gemstone, its gold circular rim, and the existing small gold wing/leaf ornament at the bottom. No other gemstones anywhere. Preserve exactly the original main gem's position, diameter, shape, green hue, facets, glossy highlights, original gold rim thickness and bottom wings. Same square canvas and existing transparent padding: do not enlarge or recenter the main gem to fill the space vacated by the top ornament. Actual transparent alpha background, no checkerboard, no text, no number, no lock, no badge, no halo, no extra objects. This is a minimal object-removal edit of a game-ready sprite, not a redesign."

## Xem và kiểm tra

Mở `http://127.0.0.1:8789/?skin-seal=1` để vào thẳng bàn Ca Sĩ Nhí. Tham số này chỉ mở màn và tắt hướng dẫn trong phiên xem, không cấp skin/ngọc, không sửa tiến độ và không ghi trạng thái bỏ qua hướng dẫn. URL thường vẫn vào sảnh.

Thêm `&skin-final=1` để xem trực tiếp layout Hàng Hiệu của Ca Sĩ Nhí trong cùng tab. Đây cũng chỉ là chọn màn xem, không mở khóa hay thay dữ liệu.

Bài kiểm tra headless dùng server, ví và tệp tiến độ riêng. Kiểm tra năm bộ qua ghép, nhận thưởng và Trang bị thật; vùng bấm trên ba kích thước điện thoại; chọn ba màu không trừ ngọc; thiếu ngọc dẫn về nguồn; lặp bấm không trừ hai lần; ghép trượt/thành công; tải lại tệp lưu; chín ngọc mở vẫn hiện nhưng không ghép lại; mục tiêu Hàng Hiệu; hướng dẫn và nút CHEAT sau khi thoát. Không đọc hoặc chụp màn hình người dùng. Các cảnh báo dọn ObjectDB/resource lúc thoát Godot đã có ở baseline vẫn còn.

Xuất full Web sau checkpoint, kiểm tra asset trong pack, HTTP/gzip, và khởi động bằng Chrome headless với hồ sơ riêng. Giữ dữ liệu SQLite của server xem thử. Bản web chỉ phục vụ trên máy cho người dùng duyệt trước khi có yêu cầu deploy.

## Sửa màu sau phản hồi

Ảnh người dùng gửi cho thấy chín viên cùng xanh tối. Kiểm tra màu trên canvas của Chrome headless riêng tái hiện đúng lỗi ở ngọc 4–9. Nguyên nhân: `COLOR` ở fragment đã chứa texture gốc; phép `COLOR *= texture_đổi_màu` nhân lại màu xanh gốc nên tím/vàng bị mất. Cả shader ngọc và shader preview dùng cùng mẫu sai này. Sửa bằng cách truyền tint từ vertex qua varying, rồi ghi màu texture kết quả đúng một lần. Cách truyền tint theo [tài liệu CanvasItem của Godot](https://docs.godotengine.org/en/stable/tutorials/shaders/shader_reference/canvas_item_shader.html#color-and-texture).

Kiểm tra web nay đọc vài điểm RGB trong lòng mỗi ngọc của canvas game headless do bài kiểm tra tự mở; xác nhận đủ ba nhóm màu trên bản xuất thật. Không đọc màn hình desktop/tab người dùng, không lưu ảnh chụp. Bài kiểm tra đã báo lỗi ngọc số 4 trên bản trước khi sửa, dù không có lỗi tải hay lỗi console. Bằng chứng trước sửa: `qa_logs/seal-colors-before-fix.json`.

## Ghép trực tiếp trên bàn

Người dùng yêu cầu bỏ cửa sổ thông tin Ghép mảnh thứ hai. Chọn ngọc chỉ chọn slot và xem giá/tỷ lệ trên bàn. Nhấn GHÉP MẢNH gọi giao dịch cũ một lần, khóa thao tác trong hiệu ứng, bay ngọc từ ví đến đúng viên đang chọn và bật luồng sáng vàng ngay trên bàn. Không mở popup Ghép mảnh. Ghép trượt rung nhẹ viên đó và báo kết quả dưới nút; thành công giữ dấu tích và tiến độ. Đủ chín mảnh vẫn mở phần thưởng và Trang bị cũ. Thiếu ngọc đi thẳng nguồn ngọc. Bản không bật prototype vẫn dùng luồng popup cũ.

Bài kiểm tra bấm thật với cả kết quả trượt/thành công xác nhận popup luôn ẩn lúc bắt đầu ghép, hiệu ứng là con của bàn chính, số ngọc đúng giá hiển thị và bấm lặp không trừ hai lần.

Theo góp ý tiếp theo, tăng độ dày các luồng truyền từ ngọc đã mở vào nhân vật thêm 30%: lõi sáng 3 → 3,9 px thiết kế, quầng sáng 14 → 18,2 px. Giữ màu, độ trong, đường cong, tốc độ hạt và bố cục.

Theo chú thích trên tab game, thêm lớp xanh đen tối 40% ngay sau ảnh nền của bàn ghép. Lớp này nằm dưới logo, nhân vật, ngọc và các nút, không bắt chuột/chạm. UI và hiệu ứng giữ độ sáng riêng, nền dịu hơn để chúng nổi bật.

Nút trên màn xem chi tiết đổi sang art game sẵn có: `btn_elipse_yellow` cho TRANG BỊ và `btn_blue_2` cho GỠ TRANG BỊ. Vùng bấm 380×78 px thiết kế, chữ đậm 30 px viết hoa. Trạng thái đang trang bị có chữ xanh sáng. Các StyleBox được nhân bản riêng theo nút trước khi đổi texture, không thay Theme dùng chung. Callback lưu/trang bị/sync vào bàn vẫn giữ; kiểm tra cả năm bộ qua Trang bị → Gỡ → Trang bị lại.
