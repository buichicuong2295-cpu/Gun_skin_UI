# 🚀 Quick Start Guide

## Cài đặt nhanh

```bash
# 1. Vào thư mục CLI trong repo ica_client_gd
cd tools/gitlab-cli

# 2. Chạy setup tự động (npm install + tạo .env + test token)
npm run setup

# 3. Chạy CLI (hoặc double-click run.bat)
npm start
```

## Sử dụng ngay

```bash
$ npm start

🎮 iCá Godot CI Pipeline Trigger Tool

✅ Cấu hình môi trường sẵn sàng
? Chọn chế độ build: 🎯 Build thường (Chọn từng bước)
? Chọn branch để build: 🌿 main
? Chọn loại build: 📦 CDN Live
? Chọn build target: 📁 release/🍎 ios
⠋ Đang trigger pipeline cho release/ios...
✅ Pipeline đã được trigger thành công!

📊 Thông tin Pipeline:
• ID: 12345
• Branch: main
• Job Name: cdn-release-ios-live
• Build Type: cdn-live
• Target: release/ios
• OS: ios
• Release Log: false
• URL: https://gitlab.zingplay.com/ica/ica_client_gd/-/pipelines/12345
```

## Troubleshooting

**Lỗi token?**
```bash
# Tạo mới tại: GitLab → User Settings → Access Tokens
# Quyền cần thiết: api, read_repository
```

**Không tìm thấy build targets?**
```bash
# CLI quét .build/ trên branch đã chọn (remote), cùng điều kiện với tools/ci/generate_*_pipeline.sh:
.build/
├── release/
│   ├── android/
│   │   ├── config.json   # APK / CDN android
│   │   ├── icons/        # Cần có cho APK
│   │   └── cdn.json      # Cần có cho CDN android
│   └── ios/
│       ├── config.json   # Cần "team_index" cho IPA
│       └── cdn.json      # Cần có cho CDN ios
└── dev1/ ...

# Vừa push folder mới? Chọn "🔄 Reload build targets" ở cuối danh sách.
```

**Project ID không tự động detect?**
```bash
# Thêm vào .env (số project id hoặc path đã encode):
GITLAB_PROJECT_ID=ica%2Fica_client_gd
```

**Muốn thông báo build ghi "Enable Release Log"?**
```bash
# Thêm vào .env của tools/gitlab-cli:
ENABLE_RELEASE_LOG=true
```

---
**⏱️ Từ 4 bước trên GitLab UI → 1 lệnh!**
