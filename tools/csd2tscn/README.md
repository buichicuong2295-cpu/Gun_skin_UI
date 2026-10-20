# CSD → TSCN Converter

Tool chuyển đổi file Cocos Studio `.csd` sang Godot `.tscn`.

## Cấu trúc

- `csd2tscn.py` — CLI chính
- `parser.py` — parse XML `.csd` thành cây node trung gian
- `converter.py` — chuyển node trung gian sang TSCN text
- `animation.py` — tạo `AnimationPlayer` từ timeline animation
- `nodes.py` — định nghĩa node và ánh xạ CSD → Godot
- `properties.py` — ánh xạ tọa độ, kích thước, màu sắc
- `resources.py` — remap và đăng ký resource

## Mở rộng gần đây

- Hỗ trợ `ScrollViewObjectData` với wrapper nội dung `Control` để giữ cấu trúc con trong Godot `ScrollContainer`
- Hỗ trợ `PanelObjectData` dùng `FirstColor` khi `SingleColor` không có, tạo `StyleBoxFlat` với `bg_color`
- Hỗ trợ `LoadingBarObjectData` / `TextureProgressBar` với giá trị percent và Scale9
- Hỗ trợ `CheckBoxObjectData` với background/checked texture và trạng thái `pressed`
- `AnimationPlayer` giờ xuất loop nếu CSD animation có `Loop="True"`
- `AnimationPlayer` xuất easing info lên key transition fields
- Khi convert folder, tool giữ nguyên thư mục `res/` và xuất các dependency `res/...` thành `res://res/...` trong output.

> Ghi chú: sẽ mở rộng hỗ trợ thêm các loại node CSD khác như `PageViewObjectData`, `SliderObjectData`, `RadioButtonObjectData`, `TextFieldObjectData`, `ParticleSystemObjectData` trong các bản sau.

## Testing

```bash
python -m unittest discover -s tests
```

## Sử dụng

Convert 1 file:

```bash
python csd2tscn.py input.csd -o output.tscn
```

Convert folder (.csd) thành thư mục .tscn theo cấu trúc và sao chép các file không phải `.csd` sang thư mục output giữ nguyên cấu trúc. Khi chạy với input folder, tool cũng tạo `project.godot` trong thư mục output:

```bash
python csd2tscn.py input_folder -o output_folder --recursive
```

Nếu muốn đặt tên project và mô tả `project.godot`:

```bash
python csd2tscn.py input_folder -o output_folder --recursive --project-name "MyGodotProject" --project-description "Generated UI scenes"
```

Nếu muốn thêm kích thước window vào `project.godot`, dùng:

```bash
python csd2tscn.py input_folder -o output_folder --recursive --window-width 640 --window-height 1136
```

Nếu tool tìm thấy file `.cfg` trong thư mục input có thẻ `SolutionSize`, nó cũng sẽ tự động copy kích thước vào `project.godot`.

Nếu tài nguyên CSD nằm ngoài thư mục input, dùng `--resource-root` để chỉ định thư mục gốc của chúng. Tùy chọn này hoạt động cả khi convert một file `.csd` đơn lẻ và khi convert một thư mục:

```bash
python csd2tscn.py input_folder -o output_folder --recursive --resource-root path/to/resources
```

```bash
python csd2tscn.py input.csd -o output.tscn --resource-root path/to/resources
```

Sử dụng file JSON remap resource:

```bash
python csd2tscn.py input.csd -o output.tscn --res-map res_map.json
```

## Lưu ý

- Tool sử dụng remap mặc định `res/...` → `res://res/...`.
- Nếu input là thư mục, output phải là thư mục.
- Tool có thể sinh `AnimationPlayer` nếu `.csd` chứa animation timeline.
