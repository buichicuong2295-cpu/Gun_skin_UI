#!/bin/sh
# generate_ipa_pipeline.sh <live|sandbox|dev>
# Port of client_master/scripts/generate_ipa_pipeline.sh: one manual IPA (TestFlight) job per .build/<folder>/ios
# that has a team (zunner build-godot -p ios on the cocos_lib macOS runner).
cat <<EOL >ipa-pipeline-$1.yml
workflow:
  rules:
    - if: '\$CI_PIPELINE_SOURCE == "parent_pipeline"'
      when: always
    - when: never

stages:
  - ipa
default:
  before_script:
    - |
      # Thông báo khi job bắt đầu
      . ./tools/ci/notification_template.sh start \$CI_JOB_NAME $1
  after_script:
    - |
      # Thông báo khi job kết thúc
      . ./tools/ci/notification_template.sh after \$CI_JOB_NAME $1
.ipa-template:
  stage: ipa
  image:
    name: zcr-pub.zingplay.com/zps-user/zunner:zunner_test
    pull_policy: always
  script: |
    # Chạy lệnh build
    chmod +x ./tools/ci/set_server_env.sh
    ./tools/ci/set_server_env.sh $1 \$BUILD_FOLDER ios
    zunner build-godot -p ios -cf \$BUILD_FOLDER/ios
  when: manual
  allow_failure: true
  tags:
    - cocos_lib # macOS runner whose zunner has build-godot (like the m3 Godot client; runner_ios / zunner_ios only builds Cocos)
EOL

found=0
for dir in .build/*/; do
    name=$(basename "$dir")
    if [ ! -f "${dir}ios/config.json" ]; then
        echo "⚠️ Bỏ qua tạo job IPA cho ${dir} vì không có ios/config.json"
        continue
    fi
    team=$(jq '.team_index' "${dir}ios/config.json")
    if [ "$team" = "null" ] || [ -z "$team" ]; then
        echo "⚠️ Bỏ qua tạo job IPA cho ${dir} vì không có team_index"
        continue
    fi
    found=1
    cat <<EOL >>ipa-pipeline-$1.yml
ipa-$name-$1:
  extends: .ipa-template
  variables:
    BUILD_FOLDER: $name
EOL
done

if [ "$found" = "0" ]; then
    cat <<EOL >>ipa-pipeline-$1.yml
ipa-none-$1:
  stage: ipa
  script: echo "No .build/*/ios folder"
  when: manual
  tags:
    - shared
EOL
fi
