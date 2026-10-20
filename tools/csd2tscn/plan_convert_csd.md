# Plan: CSD → TSCN Converter Tool

## Context
Dự án có **600 file `.csd`** (Cocos Studio Design, XML) tại `tools/ccs/cocosstudio/`. Cần viết Python script converter tự động chuyển sang Godot `.tscn` format để tái sử dụng toàn bộ UI layout, tránh thiết kế lại thủ công.

---

## 1. Tool overview

```
tools/csd2tscn/
├── csd2tscn.py              # Main entry point + CLI
├── parser.py                # Parse CSD XML → intermediate NodeTree
├── converter.py             # Convert NodeTree → Godot TSCN
├── nodes.py                 # Node type definitions (CSD ctype → Godot node)
├── properties.py            # Property mapping & coordinate transform
├── animation.py             # Animation timeline → AnimationPlayer
├── resources.py             # Texture/font path remapping
└── README.md                # Usage guide
```

**Chạy:**
```bash
# Convert 1 file
python csd2tscn.py input.csd -o output.tscn

# Batch convert thư mục
python csd2tscn.py tools/ccs/cocosstudio/game/ -o godot_bingo/scenes/ --recursive

# Với resource path mapping
python csd2tscn.py input.csd -o output.tscn --res-map res_map.json
```

---

## 2. Pipeline

```
CSD (XML) → [Parser] → NodeTree (intermediate) → [Converter] → TSCN (text)
                                                 → [Animation] → AnimationPlayer tracks
```

### 2.1 Parser (`parser.py`)
- Đọc XML bằng `xml.etree.ElementTree`
- Parse `<ObjectData>` root + recursive `<Children>/<AbstractNodeData>`
- Parse `<Animation>` block → danh sách Timeline
- Output: `CSDNode` tree + `CSDAnimation` list

```python
@dataclass
class CSDNode:
    name: str
    ctype: str                    # "ImageViewObjectData", "TextObjectData"...
    tag: int
    action_tag: int               # Dùng để link animation timeline
    size: tuple[float, float]
    position: tuple[float, float]
    anchor: tuple[float, float]
    scale: tuple[float, float]
    rotation: float
    color: tuple[int, int, int, int]  # ARGB
    visible: bool
    flip_x: bool
    flip_y: bool
    properties: dict              # Tất cả attributes còn lại theo ctype
    children: list['CSDNode']

@dataclass
class CSDAnimation:
    duration: int                 # Frames
    speed: float
    timelines: list['CSDTimeline']

@dataclass
class CSDTimeline:
    action_tag: int               # Link tới node nào
    property: str                 # "Position", "Scale", "Alpha", "VisibleForFrame"
    keyframes: list['CSDKeyframe']

@dataclass
class CSDKeyframe:
    frame_index: int
    values: dict                  # X,Y cho Position/Scale; Value cho Alpha
    easing_type: int
```

### 2.2 Node mapping (`nodes.py`)

| CSD `ctype` | Godot Node | Ghi chú |
|-------------|------------|---------|
| `GameNodeObjectData` | `Control` | Root container |
| `GameLayerObjectData` | `Control` | Full-screen layer |
| `SingleNodeObjectData` | `Control` | Basic node |
| `ImageViewObjectData` | `TextureRect` | Nếu Scale9Enable → `NinePatchRect` |
| `TextObjectData` | `Label` | Kèm font, outline, shadow |
| `ButtonObjectData` | `TextureButton` | 3 states: normal/pressed/disabled |
| `PanelObjectData` | `Panel` | Nếu ClipAble → `Panel` trong `SubViewportContainer` |
| `ScrollViewObjectData` | `ScrollContainer` | Child = content container |
| `LoadingBarObjectData` | `TextureProgressBar` | |
| `SpriteObjectData` | `Sprite2D` | |
| `CheckBoxObjectData` | `CheckBox` | (nếu tìm thấy) |

### 2.3 Property mapping (`properties.py`)

**Coordinate transform (quan trọng nhất):**
```
Cocos: origin = bottom-left, Y tăng lên trên
Godot: origin = top-left, Y tăng xuống dưới

godot_x = cocos_x - (anchor_x * width)
godot_y = parent_height - cocos_y - ((1 - anchor_y) * height)
```

**Vì CSD dùng PrePosition (relative 0-1) nên ưu tiên dùng anchor layout trong Godot:**
```
Nếu PositionPercentXEnabled + PositionPercentYEnabled:
  → Dùng Godot anchor_left/right/top/bottom = PrePosition values
  → Set anchor mode thay vì absolute position

Nếu không:
  → Dùng absolute position với Y flip
```

**Property mapping table:**

| CSD Property | Godot Property | Transform |
|-------------|----------------|-----------|
| `Size X, Y` | `size` / `custom_minimum_size` | Direct |
| `Position X, Y` | `position` | Y flip: `parent_h - y - h * (1 - anchor_y)` |
| `PrePosition X, Y` | `anchor_*` + `offset_*` | `anchor_top = 1 - PrePosition.Y` |
| `AnchorPoint ScaleX, ScaleY` | `pivot_offset` | `pivot = (anchor_x * w, (1-anchor_y) * h)` |
| `Scale ScaleX, ScaleY` | `scale` | Direct |
| `RotationSkewX` | `rotation_degrees` | Direct (nếu SkewX == SkewY) |
| `CColor R,G,B,A` | `modulate` | `Color(R/255, G/255, B/255, A/255)` |
| `Alpha` | `modulate.a` | `alpha / 255.0` |
| `Visible` | `visible` | Direct |
| `FlipX` / `FlipY` | `scale.x = -scale.x` / `scale.y = -scale.y` | Negative scale giữ flip quanh pivot/anchor |
| `TouchEnable` | (metadata only) | Không cần map |

**ImageView specific:**

| CSD | Godot | Ghi chú |
|-----|-------|---------|
| `FileData Path` | `texture = ExtResource(...)` | Path remap |
| `FileData Type="Default"` | Skip (placeholder) | |
| `Scale9Enable=True` | Dùng `NinePatchRect` thay `TextureRect` | |
| `Scale9OriginX/Y` | `patch_margin_left/top` | |
| `Scale9Width/Height` | Tính `patch_margin_right/bottom` | `right = img_w - origin_x - s9_w` |
| `LeftEage,RightEage,TopEage,BottomEage` | `patch_margin_*` | Ưu tiên dùng Eage values |


**Text specific:**

| CSD | Godot | Ghi chú |
|-----|-------|---------|
| `LabelText` | `text` | Direct |
| `FontSize` | `theme_override_font_sizes/font_size` | Direct |
| `FontResource Path` | `theme_override_fonts/font` | ExtResource |
| `HorizontalAlignmentType` | `horizontal_alignment` | HT_Left→LEFT, HT_Center→CENTER, HT_Right→RIGHT |
| `VerticalAlignmentType` | `vertical_alignment` | VT_Top→TOP, VT_Center→CENTER, VT_Bottom→BOTTOM |
| `OutlineEnabled + OutlineSize + OutlineColor` | `theme_override_*` outline settings | LabelSettings resource |
| `ShadowEnabled + ShadowOffset + ShadowColor` | `theme_override_*` shadow settings | LabelSettings resource |
| `IsCustomSize=True` | `autowrap_mode = WORD` + fixed size | |

**Button specific:**

| CSD | Godot | Ghi chú |
|-----|-------|---------|
| `NormalFileData Path` | `texture_normal` | ExtResource |
| `PressedFileData Path` | `texture_pressed` | ExtResource |
| `DisabledFileData Path` | `texture_disabled` | ExtResource |
| `Scale9Enable=True` on Button | Stretch mode = NinePatch | `stretch_mode = 3` |

**ScrollView specific:**

| CSD | Godot | Ghi chú |
|-----|-------|---------|
| `ScrollDirectionType` | Horizontal/Vertical scroll | Container type |
| `IsBounceEnabled` | (no direct equivalent) | Metadata |
| `InnerNodeSize` | Content container size | Child Control size |
| `ClipAble` | `clip_contents = true` | |

**Panel specific:**

| CSD | Godot | Ghi chú |
|-----|-------|---------|
| `ClipAble` | `clip_contents = true` | |
| `BackColorAlpha` | StyleBox bg color alpha | |
| `SingleColor` | StyleBox bg_color | |
| `FirstColor + EndColor + ColorAngle` | StyleBox gradient (approximate) | |

### 2.4 Resource path remapping (`resources.py`)

```python
# Default mapping
"res/common/Gold.png"           → "res://resources/common/Gold.png"
"res/localize/font/GL/f.ttf"    → "res://resources/fonts/GL/f.ttf"
"res/event/event12/img.png"     → "res://resources/event/event12/img.png"

# Pattern:
# "res/..." → "res://resources/..."
# "Default/..." → skip (placeholder, không tạo resource)
```

Hỗ trợ custom mapping qua JSON config:
```json
{
  "res/common/": "res://assets/common/",
  "res/localize/font/": "res://assets/fonts/",
  "res/localize/theme/": "res://assets/theme/"
}
```

### 2.5 Animation converter (`animation.py`)

CSD Animation → Godot `AnimationPlayer` + `Animation` resource.

**Frame → time:** `time_sec = frame_index / (duration * speed)`
*(CSD duration = total frames, speed = playback rate)*

**Timeline Property mapping:**

| CSD Property | Godot Track | Track Type |
|-------------|-------------|------------|
| `Position` (PointFrame X,Y) | `node:position` | `VALUE` |
| `Scale` (ScaleFrame X,Y) | `node:scale` | `VALUE` |
| `Alpha` (IntFrame Value) | `node:modulate:a` | `VALUE` |
| `VisibleForFrame` (IntFrame) | `node:visible` | `VALUE` |
| `RotationSkew` | `node:rotation_degrees` | `VALUE` |

**Easing mapping:**

| CSD EasingData Type | Godot Transition |
|---------------------|-----------------|
| 0 | LINEAR |
| 1 | EASE_IN (Sine) |
| 2 | EASE_OUT (Sine) |
| (others) | LINEAR (fallback) |

**Link timeline → node:** `ActionTag` trên Timeline match `ActionTag` trên AbstractNodeData → xác định node path trong tree.

**Output:** Nếu file CSD có animation (Duration > 0), tạo thêm `AnimationPlayer` node trong TSCN với inline Animation resource.

### 2.6 TSCN output format (`converter.py`)

Godot `.tscn` là text format:

```
[gd_scene load_steps=N format=3]

[ext_resource type="Texture2D" path="res://assets/img.png" id="1"]
[ext_resource type="FontFile" path="res://assets/font.ttf" id="2"]

[sub_resource type="LabelSettings" id="LabelSettings_1"]
font = ExtResource("2")
font_size = 25
outline_size = 2
outline_color = Color(0, 0, 0, 1)

[node name="Root" type="Control"]
layout_mode = 1
anchors_preset = 15

[node name="imgBgr" type="NinePatchRect" parent="."]
layout_mode = 0
offset_left = 30.0
offset_top = 50.0
offset_right = 610.0
offset_bottom = 175.0
texture = ExtResource("1")
patch_margin_left = 96
patch_margin_top = 20
patch_margin_right = 96
patch_margin_bottom = 20

[node name="labelContent" type="Label" parent="imgBgr"]
layout_mode = 0
offset_left = 119.0
offset_top = 14.0
offset_right = 554.0
offset_bottom = 108.0
text = "Welcome to Tambola Blitz!"
label_settings = SubResource("LabelSettings_1")
horizontal_alignment = 1
vertical_alignment = 1
```

**Converter steps:**
1. Collect tất cả ExtResource (textures, fonts) → gán ID tăng dần
2. Tạo SubResource cho LabelSettings (nếu có outline/shadow)
3. Traverse CSDNode tree → emit `[node]` sections
4. Tính `parent` path từ tree hierarchy
5. Nếu có animation → emit AnimationPlayer + Animation resource

---

## 3. Bugfix log

### 3.1 Absolute positioning không tính anchor point (properties.py)
**Vấn đề:** `calc_raw_offsets()` dùng `left = px`, `top = parent_h - py` — coi position là top-left corner, nhưng trong Cocos position luôn là vị trí **anchor point**. Kết quả: node bị dịch `(ax*w, (1-ay)*h)` pixel.

**Fix:** Dùng `calc_offsets()` (có tính anchor) thay `calc_raw_offsets()` cho absolute positioning trong `converter.py:_emit_layout()`.

```python
# Sai (cũ):
left = px              # → position của anchor, không phải left edge
top = parent_h - py    # → không trừ (1-ay)*h

# Đúng (mới) — dùng calc_offsets():
left = px - ax * w
top = parent_h - py - h * (1 - ay)
```

### 3.2 Root node bị lệch (converter.py)
**Vấn đề:** Root node có size (640, 1136), anchor (0.5, 0.5), position (0,0) → công thức ra offset_left=-320, offset_top=568. Sai hoàn toàn vì root Cocos luôn fill screen từ (0,0).

**Fix:** Root node có size cụ thể → set offset trực tiếp `(0, 0, w, h)`. Root node size (0,0) → dùng `anchors_preset=15` (full rect).

### 3.3 Percent-positioned + percent-sized nodes bị gấp đôi size (converter.py)
**Vấn đề:** Khi `percent_w=True`, anchors đã xác định width (anchor_left=0, anchor_right=1), nhưng code vẫn thêm offsets `(-half_w, +half_w)` → node rộng gấp đôi.

**Fix:** Khi `percent_w=True` → `offset_left=0, offset_right=0`. Chỉ tính offset khi `percent_w=False` (node có absolute size, chỉ position là percent).

```python
# percent_x=True, percent_w=True → offsets = 0 (anchors define size)
# percent_x=True, percent_w=False → offsets center node around anchor
```

---

## 4. Xử lý edge cases

| Case | Xử lý |
|------|-------|
| `FileData Type="Default"` | Skip texture, output node không có texture |
| `Position` trống (`<Position />`) | Default (0, 0) |
| `AnchorPoint` trống (`<AnchorPoint />`) | Default (0, 0) → Godot top-left |
| `PercentWidthEnabled + PercentHeightEnabled` | Dùng anchor stretch mode |
| Node `Size = (0, 0)` (root GameNodeObjectData) | Set `anchors_preset = 15` (full rect) hoặc giữ (0,0) |
| `FlipX="True"` trên ImageView | `scale.x = -scale.x` trên TextureRect / Sprite2D | Negative scale giữ flip quanh pivot/anchor |
| Localized files (GL/IN/PH) | Convert tất cả, giữ cấu trúc thư mục locale |
| Duplicate font/texture paths | Reuse cùng ExtResource ID |
| Text `LabelText` chứa ký tự đặc biệt | XML escape đã xử lý bởi parser |
| Button chỉ có NormalFileData | Pressed/Disabled = null → Godot chỉ set `texture_normal` |
| Panel với gradient (FirstColor + EndColor) | Tạo StyleBoxFlat, chỉ dùng FirstColor (Godot ko native gradient StyleBox) |
| ScrollView InnerNodeSize | Tạo child Control với min size = InnerNodeSize |
| Deeply nested (5+ levels) | Recursive, không giới hạn depth |

---

## 5. File cần tạo

| File | Dòng ước tính | Mô tả |
|------|---------------|-------|
| `csd2tscn.py` | ~80 | CLI entry, argparse, batch processing |
| `parser.py` | ~150 | XML → CSDNode tree + CSDAnimation |
| `nodes.py` | ~60 | Dataclass definitions, ctype → Godot type map |
| `converter.py` | ~300 | CSDNode tree → TSCN text output |
| `properties.py` | ~200 | Property mapping, coordinate transform, Scale9 calc |
| `animation.py` | ~120 | Animation timeline → AnimationPlayer tracks |
| `resources.py` | ~60 | Path remapping, ExtResource registry |
| **Total** | **~970** | |

---

## 6. Thứ tự implement

| Step | Việc | Output kiểm tra |
|------|------|-----------------|
| 1 | `nodes.py` — dataclass definitions | N/A |
| 2 | `parser.py` — parse XML → CSDNode tree | Print tree từ DialogTips.csd |
| 3 | `resources.py` — path remapping + ExtResource registry | Danh sách resources từ 1 file |
| 4 | `properties.py` — coordinate transform + property mapping | Test position flip |
| 5 | `converter.py` — basic output (Control, TextureRect, Label) | Convert DialogTips.csd → mở trong Godot |
| 6 | Thêm NinePatchRect, TextureButton, Panel, ScrollContainer, TextureProgressBar | Convert OfferLayer1.csd, Event12Scene.csd |
| 7 | `animation.py` — AnimationPlayer output | Convert OfferLayer1.csd (có animation Duration=75) |
| 8 | `csd2tscn.py` — CLI + batch mode | Batch convert 600 files |
| 9 | Test & fix — mở 10+ converted scenes trong Godot Editor | Visual check |

---

## 7. Verification

- [ ] Convert `DialogTips.csd` → mở trong Godot, layout đúng
- [ ] Convert `OfferLayer1.csd` → animation play đúng trong Godot
- [ ] Convert `Event12Scene.csd` → ScrollView hoạt động
- [ ] Convert `settingLayer.csd` → buttons clickable, Scale9 đúng
- [ ] Convert `LobbyLayer.csd` → complex layout đúng
- [ ] Batch convert 600 files → không crash, không file lỗi
- [ ] Localized variants (GL vs IN) → output đúng paths khác nhau
- [ ] Tất cả textures/fonts → ExtResource paths hợp lệ
