# Tiêu đề Ngọc Hóa Trang Phục

## Bản chỉ có chữ đang sử dụng

Theo góp ý tiếp theo, bỏ áo, dải nền, hoa/ngọc và toàn bộ trang trí. Chỉ giữ bốn chữ vàng viền tím. Công cụ image_gen tích hợp chỉnh từ bản logo trên, kết quả `scenes/event/skin_puzzle_demo/card_ui/title-ngoc-hoa-text-only.png`. `title-ngoc-hoa-text-only.tres` là AtlasTexture lấy vùng chữ với khoảng đệm, tránh phần alpha trống làm chữ quá nhỏ trong UI. Không sửa PNG bằng script. Hằng TITLE dùng AtlasTexture này; các bản logo trước vẫn được giữ để phục hồi.

Prompt bản chỉ có chữ:

> Edit the supplied Vietnamese game title logo into a TEXT-ONLY transparent wordmark. Exact lettering on ONE horizontal line: NGỌC HÓA TRANG PHỤC. Keep the playful bold rounded gold/yellow beveled 3D letters and tight dark purple outline style of the reference. Remove EVERYTHING except the actual letterforms and their close outline/shadow: no armor, shirt, shoulders, star, jewel, pearl, flower, ribbon, banner, plaque, frame, trailing flourish, ornament or backdrop. No isolated decorations. All spaces between and around letters must be transparent. Spell every Vietnamese diacritic correctly: NGỌC with dot below O; HÓA with acute above O; PHỤC with dot below U. Center the four words with even spacing; whole wordmark visible with a small transparent safe margin. Wide horizontal compact text-only logo, transparent alpha background. Not a poster or UI mockup.

## Bản có áo trước góp ý

26/11/2026. Người dùng yêu cầu đổi tiêu đề, gắn chủ đề đổi skin/trang phục, có chữ “ngọc” và chỉ ba đến bốn chữ. Đã đề xuất ba phương án và dựng thử phương án đầu **NGỌC HÓA TRANG PHỤC** trong lúc tiếp tục chỉnh UI. Có thể đổi theo lựa chọn tiếp theo của người dùng.

Nguồn: `scenes/event/skin_puzzle_demo/card_ui/title.png`. Công cụ: image_gen tích hợp, không dùng CLI. Kết quả: `scenes/event/skin_puzzle_demo/card_ui/title-ngoc-hoa-trang-phuc.png`, 2105×747, PNG RGBA. Logo cũ được giữ. `card_demo.gd` dùng asset mới qua hằng TITLE.

Prompt:

> Edit this existing transparent Vietnamese mobile game feature title logo. Preserve the existing purple and gold fantasy banner, armor and star above, pink pearl/flower at the right, thick gold bevel lettering, dark purple outline, playful legible style and wide horizontal proportions. Replace all existing title lettering with exactly these FOUR Vietnamese words on ONE line: “NGỌC HÓA TRANG PHỤC”. Spell every Vietnamese accent correctly, especially NGỌC and PHỤC with dot below, HÓA acute accent. No extra words, no subtitles, no UI, no scene background, no checkerboard. Make all four words large and readable with even spacing, balanced composition and enough room for accents. Transparent background; preserve soft edges and all decorative motifs without cropping. This is a replacement in-game logo asset, not a poster or mockup.
