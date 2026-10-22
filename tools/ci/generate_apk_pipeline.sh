#!/bin/sh
# generate_apk_pipeline.sh <live|sandbox|dev>
# Port of client_master/scripts/generate_apk_pipeline.sh: one manual APK job per .build/<folder>/android
# (zunner build-godot instead of zunner build).
cat <<EOL >apk-pipeline-$1.yml
workflow:
  rules:
    - if: '\$CI_PIPELINE_SOURCE == "parent_pipeline"'
      when: always
    - when: never

stages:
  - apk
default:
  before_script:
    - |
      # Thông báo khi job bắt đầu
      . ./tools/ci/notification_template.sh start \$CI_JOB_NAME $1
  after_script:
    - |
      # Thông báo khi job kết thúc
      . ./tools/ci/notification_template.sh after \$CI_JOB_NAME $1
.apk-template:
  stage: apk
  image:
    name: zcr-pub.zingplay.com/zps-user/zunner:zunner_test
    pull_policy: always
  script: |
    # Chạy lệnh build
    chmod +x ./tools/ci/set_server_env.sh
    ./tools/ci/set_server_env.sh $1 \$BUILD_FOLDER android
    zunner build-godot -cf \$BUILD_FOLDER/android
  when: manual
  allow_failure: true
  tags:
    - shared
EOL

found=0
for dir in .build/*/; do
    name=$(basename "$dir")
    # cần thư mục android (config.json + icons) trong từng thư mục build
    if [ ! -f "${dir}android/config.json" ] || [ ! -d "${dir}android/icons" ]; then
        echo "⚠️ Bỏ qua tạo job APK cho ${dir} vì không có android/config.json hoặc android/icons"
        continue
    fi
    found=1
    cat <<EOL >>apk-pipeline-$1.yml
apk-$name-$1:
  extends: .apk-template
  variables:
    BUILD_FOLDER: $name
EOL
done

# a child pipeline needs at least one job
if [ "$found" = "0" ]; then
    cat <<EOL >>apk-pipeline-$1.yml
apk-none-$1:
  stage: apk
  script: echo "No .build/*/android folder"
  when: manual
  tags:
    - shared
EOL
fi
