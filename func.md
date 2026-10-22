# Trạng thái port client_master → Godot (cập nhật 2026-10-22)

Chú thích: ✅ xong (đã port, có test) · 🟡 xong phần chính, còn phần nhỏ · 🔧 đang làm (chưa commit) · ❌ chưa làm
Session phụ trách: **lobby** (session này), **bb** (room, freemode, offer, PopupRuleManager, layout), **d8** (event,
prophecy), **e8** (minigame, endless boss — đang tạm dừng). "Native" = cần bản app (iOS/Android), làm sau.

## Freemode (phòng chơi) — bb
- 🟡 Phòng chơi: cá, súng, đạn, item, buff, boss, jackpot, super mode, share board, bot, chat, tương tác người chơi.
- 🔧 Pool / layout (bb đang làm, chưa commit). Còn ~27 TODO.
- ❌ Hook guild trong phòng: hiện guild của người chơi khác, token giải đấu (API đã có, bb sẽ nối).
- ❌ API tutorial trong phòng: ẩn ghế khi học, bong bóng "bắt tôi đi" của cá, quà tân thủ, bot cho tutorial, sự kiện
  tay chỉ (đã có guard, tutorial vẫn chạy).
- ❌ Tiết kiệm pin: giảm FPS trong phòng (setting đã lưu lựa chọn).

## Event — d8
- ✅ Event 01, 13, 15, 16, 22, 23, 24, 25, 27, 28, 30, 31, 33, 35; banner sự kiện, danh sách sự kiện đang chạy,
  event x shop.
- ❌ Event 02, 14, 34 (JS vẫn dùng: 34 có trong ưu tiên sự kiện / banner, 14 có màn riêng).
- 🟡 EventMilestoneWidget: badge điểm ở mốc cuối đặt sai khi popup chưa vào tree (streak / pinball đã tự sửa, base
  chưa).

## Card collection (Bộ sưu tập thẻ) — chưa ai nhận
- ❌ Chưa port (49 file JS; dùng ở menu sự kiện, phòng chơi, event 30, share board, rương thẻ).

## Minigame — e8
- ✅ Bầu cua, Bingo, Lật cá, Slot 3, Nốc index, menu minigame, exp minigame.
- — Poker: JS đã tắt, không làm.
- 🟡 Còn ~68 TODO nhỏ.

## Endless boss — e8
- ✅ Đã port (còn ~22 TODO).

## Pinball — lobby
- ✅ Màn pinball, quà tích lũy (mốc), nút vòng quay ở lobby (X gem/lượt), gợi ý khi ít vàng.
- ❌ Nút cheat "pinballgift" trong bàn pinball.

## Payment (shop) — lobby
- ✅ Shop VN: kênh nạp, gói, quà kênh, thẻ Zing, SMS (chọn nhà mạng), ATM, ví điện thoại, ZaloPay (+ banner
  khuyến mãi), VietQR; nút + vàng / gem ở lobby; tỉ lệ token theo membership.
- ❌ Popup hướng dẫn nhiệm vụ kênh nạp (channelMission, nút "?" trên tab kênh).
- ❌ IAP Google / Apple (native), các luồng thanh toán thị trường khác, mua giả qua cheat.

## Offer — bb
- ✅ Icon / popup offer, offer trong phòng.
- 🔧 Ưu đãi nạp lần đầu, popup kênh thanh toán, offer tự hiện ở lobby, PopupRuleManager (bb đang làm, chưa commit).
- ❌ Offer coupon (phiếu giảm giá offer; guild quest có thể thưởng coupon).

## Prophecy — d8
- 🟡 Đã port. Còn: icon đổi tiền trong gợi ý quà, làm mới theo chu kỳ sự kiện.

## Streak — lobby
- ✅ Popup chuỗi ngày, mốc thưởng, popup toàn bộ mốc (StreakMPPopup), lửa ở lobby, membership (giữ chuỗi, gợi ý),
  chấm đỏ (gồm quà VIP).
- ❌ Nút cheat streak.

## Lobby — lobby
- ✅ Thông tin người chơi, tag VIP / membership, vàng / gem / vỏ sò, nút dưới (thư, cửa hàng huy chương, nhiệm vụ,
  túi đồ, cộng đồng, làng chài), cột offer / sự kiện, wheel / minigame, trợ lý (pet), gợi ý vỏ sò, giới hạn thời gian
  chơi, mở khóa tính năng, xếp hạng, khảo sát, thư (changelog), vật phẩm hết hạn, coupon VIP, cảnh báo, đổi vật phẩm /
  skin, đường bay vật phẩm về nút.
- ✅ Hàng đợi popup lần đầu vào / các lần sau (tối đa 5).
- ✅ Làng chài (guild): kết nối riêng, nút + chấm đỏ, giới thiệu / đổi chức vụ / nhận quà, tìm kiếm, tạo / sửa, huy
  hiệu, khu vực, màn chính, chi tiết, thành viên (thăng / giáng / kick), thư xin vào / mời, cống hiến tuần, tin tức +
  chat, giải đấu + bảng xếp hạng, nhiệm vụ, cống hiến, cửa hàng làng.
  (Các màn bên trong guild mới test bằng dữ liệu giả: tài khoản test chưa có guild.)
- ✅ Membership: popup thẻ, lên cấp, gia hạn (đầu tháng), chúc mừng, đánh giá, dùng thử, reset, voucher; nối vào
  bản đồ, nhiệm vụ, khung hồ sơ, streak, shop.
- ✅ Tutorial (tân thủ): tài khoản mới vào thẳng phòng học bắn, các bước / nhiệm vụ, phần thưởng, mở tính năng ở lobby.
  (Sandbox đang tắt tutorial: chỉ test bằng gói tin giả.)
- ✅ Menu cộng đồng (bạn bè + mời bạn), mời bạn (H5), gợi ý cập nhật (không hiện trên web, như JS).
- ✅ Bạn bè, thư, nhiệm vụ, túi đồ, hồ sơ (+ trùng sinh, thành tích), VIP, điểm danh hằng ngày, cửa hàng huy chương,
  vòng quay may mắn, ngôi sao may mắn, hộp mù, gift voucher, đổi vật phẩm.
- ❌ Chia sẻ link mời bạn (native / Facebook), BI log / client log.

## Menu setting — lobby
- ✅ Setting: nhạc / hiệu ứng, tiết kiệm pin, đặt tên / đổi tên, ngôn ngữ, fanpage, đăng xuất, nút cheat.
  - ❌ Ngôn ngữ: ảnh có chữ chưa đổi theo, chưa áp dụng ngôn ngữ đã chọn khi mở lại game.
- ✅ Thư viện cá (hướng dẫn + danh sách cá).
- 🟡 Đại hải trình (map saga): còn TODO nhỏ (mở khóa bản đồ sau khi unlock).
- ✅ Gift code.
- ✅ Đăng xuất.
- ✅ Cheat (chỉ bản không phải live): menu cheat, chọn item / token, nút nổi, menu thử UI, cheat làng chài.
  - ❌ Nút cheat trong module khác: shop (mua giả), nhận ngọc trai, streak, pinball, endless boss, nốc index.

## Khác
- ✅ Đăng nhập bằng ID, kết nối, hệ thống thông báo, popup chung.
- ❌ Đăng nhập Portal / Facebook / Google / Apple (SDK, native).
- ❌ Bộ chuyển layout: ảnh có tên kèm thư mục (vd. `guild-league/...`) bị rơi khỏi .tscn — các view guild đang nạp
  lại bằng code.
