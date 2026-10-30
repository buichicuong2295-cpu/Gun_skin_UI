# 🚀 Hướng dẫn sử dụng tính năng Preset và Lịch sử Build

## 📋 Tổng quan

- **⚡ Build từ Preset**: Lưu trữ và tái sử dụng các config build (có thể chạy nhiều config cùng lúc)
- **📚 Build từ Lịch sử**: Xem và build lại từ các config đã sử dụng gần đây (có URL pipeline)

## 🎯 Menu chính

Khi chạy CLI, bạn sẽ thấy menu với 3 lựa chọn:

```
🎯 Build thường (Chọn từng bước)
⚡ Build từ Preset
📚 Build từ Lịch sử
```

## ⚡ Tính năng Preset

### Tạo Preset
**Lưu ý**: Preset chỉ có thể tạo bằng cách edit trực tiếp file `build_preset.json` (trong `tools/gitlab-cli/`) với cấu trúc bên dưới. CLI không tự hỏi lưu preset sau khi build.

### Sử dụng Preset
1. Chọn **"Build từ Preset"**
2. Chọn preset từ danh sách (preset có nhiều target sẽ hiển thị [target1, target2])
3. Xem lại danh sách pipeline sẽ trigger
4. Xác nhận - hệ thống sẽ trigger từng pipeline tuần tự với delay 1s

### Các field của một config

| Field | Giá trị |
|---|---|
| `branch` | Branch trên remote, vd `main` |
| `buildType` | `<apk\|ipa\|cdn>-<live\|sandbox\|dev>`, vd `cdn-live` |
| `buildTarget` | Tên folder trong `.build/` (`release`, `dev1`...) với apk / ipa; `<folder>/android` hoặc `<folder>/ios` với cdn. Có thể là array để build nhiều target |

Config sai (vd CDN thiếu `/android` / `/ios`) sẽ báo lỗi ngay khi trigger, không tạo pipeline.

### Ví dụ `build_preset.json`
```json
[
  {
    "name": "APK Dev - dev1 & dev2",
    "configs": [
      {
        "branch": "main",
        "buildType": "apk-dev",
        "buildTarget": ["dev1", "dev2"]
      }
    ]
  },
  {
    "name": "CDN Live - release Android + iOS",
    "configs": [
      {
        "branch": "main",
        "buildType": "cdn-live",
        "buildTarget": ["release/android", "release/ios"]
      }
    ]
  },
  {
    "name": "Sandbox - APK + IPA release",
    "configs": [
      {
        "branch": "main",
        "buildType": "apk-sandbox",
        "buildTarget": "release"
      },
      {
        "branch": "main",
        "buildType": "ipa-sandbox",
        "buildTarget": "release"
      }
    ]
  }
]
```

## 📚 Tính năng Lịch sử Build

### Tự động lưu lịch sử
- Mỗi lần build thành công sẽ tự động được lưu vào lịch sử (kèm URL pipeline)
- Lưu tối đa 20 lần build gần nhất
- Chỉ lưu config (branch / buildType / buildTarget), không lưu token hay pipeline variables

### Sử dụng Lịch sử
1. Chọn **"Build từ Lịch sử"**
2. Chọn config từ danh sách (hiển thị ngày build)
3. Xem lại thông tin bao gồm **URL pipeline lần trước**
4. Xác nhận build lại

### Cấu trúc `build_history.json`
```json
[
  {
    "id": "1704240000000",
    "pipelineId": 12345,
    "pipelineUrl": "https://gitlab.zingplay.com/ica/ica_client_gd/-/pipelines/12345",
    "config": {
      "branch": "main",
      "buildType": "cdn-live",
      "buildTarget": "release/ios"
    },
    "timestamp": "2024-01-03T00:00:00.000Z",
    "displayName": "cdn-live - release/ios (main)"
  }
]
```

## 🚀 Tính năng Multiple Config Build

### Ví dụ sử dụng:
1. Tạo preset "CDN Live" với 2 targets: `release/android`, `release/ios`
2. Mỗi lần chạy preset này sẽ trigger 2 pipeline
3. Kết quả hiển thị tổng hợp: thành công/thất bại cho từng pipeline
4. Mỗi pipeline thành công đều được lưu vào lịch sử riêng biệt

## 📁 Vị trí file

```
tools/gitlab-cli/
├── build_preset.json    # Preset (sửa tay, nằm cùng tool)
├── cli.js
└── ...

%LOCALAPPDATA%\ica-gd-gitlab-cli\    (macOS: ~/Library/Application Support/..., Linux: ~/.local/share/...)
├── build_history.json   # Lịch sử build
└── cache.json           # Cache branches / build targets
```

Thư mục data riêng `ica-gd-gitlab-cli`, không dùng chung cache / lịch sử với tool của ica/client (`ica-gitlab-ci`).

## 💡 Tips sử dụng

1. **Đặt tên preset có ý nghĩa**: VD: "CDN Live - release Android + iOS"
2. **Sử dụng lịch sử để debug**: mở URL pipeline lần trước để so sánh
3. **Tận dụng multiple config**: preset nhiều target để build hàng loạt
4. **Edit trực tiếp JSON**: có thể chỉnh configs trong file JSON để tùy chỉnh nhanh

## 🚨 Lưu ý

- **File JSON tự động tạo**: lần đầu chạy CLI, `build_preset.json` và `build_history.json` được tạo với nội dung `[]` nếu chưa có
- **Backward compatibility**: hỗ trợ cả preset cũ (`config` đơn) và mới (`configs` nhiều)
- **Trigger delay**: có delay 1s giữa các pipeline để tránh overload
- **ENABLE_RELEASE_LOG**: nếu bật trong `.env`, preset có build APK / IPA live sẽ hỏi xác nhận trước khi trigger
