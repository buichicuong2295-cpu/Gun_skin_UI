#!/bin/sh
# generate_cdn_pipeline.sh <live|sandbox|dev>
# Port of client_master/scripts/generate_cdn_pipeline.sh: one manual CDN job per .build/<folder>/<os>/cdn.json
# (zunner pack-godot exports the .pck and uploads it to the folder's CDN remote).
cat <<EOL >cdn-pipeline-$1.yml
workflow:
  rules:
    - if: '\$CI_PIPELINE_SOURCE == "parent_pipeline"'
      when: always
    - when: never

stages:
  - cdn

default:
  before_script:
    - |
      # Thông báo khi job bắt đầu
      . ./tools/ci/notification_template.sh start \$CI_JOB_NAME $1
  after_script:
    - |
      # Thông báo khi job kết thúc
      . ./tools/ci/notification_template.sh after \$CI_JOB_NAME $1
.cdn-template:
  stage: cdn
  image:
    name: zcr-pub.zingplay.com/zps-user/zunner:zunner_test
    pull_policy: always
  script: |
    # Chạy lệnh build
    chmod +x ./tools/ci/set_server_env.sh
    ./tools/ci/set_server_env.sh $1 \$CDN_FOLDER \$CDN_OS
    echo "=== CDN pack: \$CDN_FOLDER/\$CDN_OS -> \$(grep -o '"remote": *"[^"]*"' .build/\$CDN_FOLDER/\$CDN_OS/cdn.json) ==="
    zunner pack-godot -cf \$CDN_FOLDER/\$CDN_OS
  when: manual
  allow_failure: true
  tags:
    - shared
EOL

# jobs set CDN_FOLDER / CDN_OS, not BUILD_FOLDER / BUILD_OS: the parent pipeline forwards its global BUILD_OS
# (android) to the child pipeline and a forwarded variable beats a job variable (an iOS job packed the Android preset)
found=0
for dir in .build/*/; do
    name=$(basename "$dir")
    for os in android ios; do
        if [ ! -f "${dir}${os}/cdn.json" ]; then
            continue
        fi
        found=1
        cat <<EOL >>cdn-pipeline-$1.yml
cdn-$name-$os-$1:
  extends: .cdn-template
  variables:
    CDN_FOLDER: $name
    CDN_OS: $os
EOL
    done
done

if [ "$found" = "0" ]; then
    cat <<EOL >>cdn-pipeline-$1.yml
cdn-none-$1:
  stage: cdn
  script: echo "No .build/*/<os>/cdn.json"
  when: manual
  tags:
    - shared
EOL
fi
