# 🎮 iCá Godot CI Pipeline CLI Tool

Công cụ CLI để trigger GitLab CI pipeline cho iCá Godot client (`ica/ica_client_gd`). Thay vì Run pipeline trên GitLab UI → chờ `generate_pipelines` → start child pipeline → start đúng job, bạn chỉ cần chạy một lệnh và chọn.

## ✨ Tính năng

- 🔐 **Authentication tự động**: Kiểm tra và setup GitLab Personal Access Token
- 🌳 **Branch selection**: Danh sách branches từ remote, mới nhất lên đầu (cache, có Reload)
- 🎯 **Build type selection**: Menu dạng cây CDN / APK / IPA → Live / Sandbox / Dev
- 📁 **Smart target scanning**: Quét `.build/` trên branch đã chọn (GitLab API), cùng điều kiện với `tools/ci/generate_*_pipeline.sh`
- ⚡ **Preset & Lịch sử**: Build lại nhiều pipeline một lần (xem [PRESET_GUIDE.md](PRESET_GUIDE.md))
- ⌨️ **Điều hướng nhanh**: ← quay lại, gõ chữ cái đầu để nhảy tới build target, ↑↓ vòng đầu ↔ cuối
- 💾 **Cache bền**: branches / build targets / lịch sử lưu ở AppData (`%LOCALAPPDATA%\ica-gd-gitlab-cli`), không lẫn với tool của ica/client

## 🛠️ Cài đặt

### Quick Start (Khuyến nghị)

```bash
# 1. Vào thư mục CLI
cd tools/gitlab-cli

# 2. Cài đặt dependencies
npm install

# 3. Setup tự động (interactive)
npm run setup

# 4. Validate cấu hình
npm run validate

# 5. Chạy CLI
npm start
```

### Manual Setup

### 1. Cài đặt dependencies

```bash
npm install
```

### 2. Cấu hình GitLab Personal Access Token

CLI sẽ tự động hướng dẫn bạn tạo token nếu chưa có:

1. Đi tới GitLab → User Settings → Access Tokens
2. Tạo token mới với quyền: `api`, `read_repository`
3. Copy token và CLI sẽ lưu vào file `.env` (đã gitignore)

### 3. Cấu hình Project ID (tùy chọn)

CLI tự detect `ica/ica_client_gd` từ `git remote origin` (có hay không có đuôi `.git` đều được). Nếu không detect được, thêm vào `.env`:

```bash
GITLAB_PROJECT_ID=ica%2Fica_client_gd   # hoặc số project id
GITLAB_URL=https://gitlab.zingplay.com/api/v4
```

## 🚀 Sử dụng

### Available Commands

```bash
npm start        # Chạy CLI tool chính (hoặc run.bat)
npm run setup    # Setup và cấu hình lần đầu
npm run validate # Kiểm tra toàn bộ setup (chỉ gọi API đọc)
npm run demo     # Xem demo workflow
npm test         # Unit test phần dựng pipeline variables
```

### Interactive workflow

1. **Chọn branch**: lấy từ remote (`git fetch`), có "🔄 Reload danh sách branch"
2. **Chọn build type** (dạng cây — Enter ở mục cha để mở/đóng, Enter ở mục con để chọn):
   - 📦 CDN → Live / Sandbox / Dev
   - 📱 APK → Live / Sandbox / Dev
   - 🍎 IPA → Live / Sandbox / Dev
3. **Chọn build target**: quét `.build/<folder>/` trên branch:
   - **APK**: có `android/config.json` + `android/icons/`
   - **IPA**: có `ios/config.json` với `team_index`
   - **CDN**: mỗi `<folder>/android` và `<folder>/ios` có `config.json` + `cdn.json`
4. **Confirm và trigger**: hiển thị Job name + link pipeline, lưu vào lịch sử

Sau khi trigger xong CLI quay về bước chọn build target để build tiếp.

## 🏗️ Architecture

### Key Variables (gửi khi tạo pipeline)

| Build target chọn | `BUILD_TYPE` | `ENVIRONMENT` | `BUILD_FOLDER_CLI` | `BUILD_OS` | `JOB_NAME_CLI` |
|---|---|---|---|---|---|
| APK Live → `release` | `apk` | `live` | `release` | — | `apk-release-live` |
| IPA Sandbox → `dev1` | `ipa` | `sandbox` | `dev1` | — | `ipa-dev1-sandbox` |
| CDN Dev → `release/ios` | `cdn` | `dev` | `release` | `ios` | `cdn-release-ios-dev` |

Luôn kèm `TRIGGER_SOURCE=cli` và `ENABLE_RELEASE_LOG=true|false` (từ `.env`, `notification_template.sh` ghi "Enable Release Log" vào thông báo). Thông báo Telegram dùng `TELEGRAM_CHAT_ID` của project như các job ica khác, CLI không gửi biến Telegram.

Các biến được dựng bởi một hàm thuần `buildPipelineVariables(config, environment)` trong `GitHandler.js`; config sai (build type lạ, CDN thiếu OS) báo lỗi ngay trước khi gọi API. Unit test: `tests/pipeline_variables.test.js`.

### Job Flow

```mermaid
graph TD
    A[CLI Trigger] --> B[Set Variables]
    B --> C{BUILD_TYPE}
    C -->|apk| D[apk-build job]
    C -->|ipa| E[ipa-build job]
    C -->|cdn| F[cdn-build job]
    D --> G[Send Telegram Notification]
    E --> G
    F --> G
```

## 🔧 Development

### Project Structure

```
ica_client_gd/
├── .gitlab-ci.yml            # CI: generate_pipelines (UI) + apk-build / ipa-build / cdn-build (CLI)
├── .build/                   # Build folders: <folder>/android, <folder>/ios
└── tools/
    ├── ci/                   # generate_*_pipeline.sh, set_server_env.sh, notification_template.sh
    └── gitlab-cli/
        ├── cli.js             # Main CLI application (flow, preset, lịch sử)
        ├── ConsoleHandler.js  # Prompt, menu cây build type, điều hướng phím
        ├── GitHandler.js      # Git / GitLab API, quét build targets, buildPipelineVariables
        ├── paths.js           # Thư mục data trong AppData
        ├── setup.js           # Setup và configuration tool
        ├── validate.js        # Validation tool
        ├── demo.js            # Demo workflow
        ├── build_preset.json  # Preset (sửa tay)
        ├── tests/             # node --test
        ├── .env.example       # Environment template
        ├── README.md          # Documentation chi tiết
        └── QUICKSTART.md      # Quick start guide
```

## 📞 Support

Nếu gặp vấn đề:

1. Chạy `npm run validate` để check setup
2. Kiểm tra GitLab Personal Access Token có đủ quyền (`api`, `read_repository`)
3. Verify Project ID trong `.env`
4. Build target mới không hiện? Chọn "🔄 Reload build targets" (danh sách được cache theo build type + branch)
5. Xem logs chi tiết trong terminal

---

**Developed with ❤️ for iCá Game Team**
