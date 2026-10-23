#!/bin/sh
# Port of client_master/scripts/notification_template.sh (Telegram + apk tracker), paths: .build/<folder>/<os>/
if [ -z "$BUILD_FOLDER" ] && [ ! -z "$CI_JOB_NAME" ]; then
  export BUILD_FOLDER=$2
fi

# Hàm escape HTML cho Telegram (escape < > &)
# Quan trọng: phải escape & trước, sau đó mới escape < và >
if [ -f "./tools/ci/json_extends.sh" ]; then
  . "./tools/ci/json_extends.sh"
else
  SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd)
  . "$SCRIPT_DIR/json_extends.sh"
fi

escape_html() {
  if [ -z "$1" ]; then
    echo ""
    return
  fi
  # Escape & trước (phải escape đầu tiên)
  # Sau đó escape < và >
  printf '%s' "$1" | sed 's/&/\&amp;/g' | sed 's/</\&lt;/g' | sed 's/>/\&gt;/g'
}

is_truthy() {
  case "$(printf '%s' "$1" | tr '[:upper:]' '[:lower:]')" in
    1|true|yes|y|on) return 0 ;;
    *) return 1 ;;
  esac
}

send_telegram_message() {
  MESSAGE_TEXT="$1"
  THREAD_ID="${TELEGRAM_MESSAGE_THREAD_ID:-${MESSAGE_THREAD_ID:-$TELEGRAM_THREAD_ID}}"

  if [ -n "$THREAD_ID" ]; then
    curl -s -X POST "${TELEGRAM_URL}/bot${TELEGRAM_BOT_TOKEN}/sendMessage" \
      -d "chat_id=${TELEGRAM_CHAT_ID}" \
      -d "message_thread_id=${THREAD_ID}" \
      -d "parse_mode=HTML" \
      --data-urlencode "text=${MESSAGE_TEXT}"
  else
    curl -s -X POST "${TELEGRAM_URL}/bot${TELEGRAM_BOT_TOKEN}/sendMessage" \
      -d "chat_id=${TELEGRAM_CHAT_ID}" \
      -d "parse_mode=HTML" \
      --data-urlencode "text=${MESSAGE_TEXT}"
  fi
}

# Gửi thông tin build về apk tracker.
#   $1: loại build (apk | cdn)
#   $2: mode của job (live | sandbox)
send_build_info() {
  TRACKER_KIND="$1"
  TRACKER_MODE="$2"

  if [ "$TRACKER_KIND" = "cdn" ]; then
    # Mặc định dùng chung tracker với APK, chỉ đổi sang endpoint cdn-ingest.
    TRACKER_API="$CI_CDN_TRACKER_API"
    if [ -z "$TRACKER_API" ] && [ -n "$CI_APK_TRACKER_API" ]; then
      TRACKER_API="${CI_APK_TRACKER_API%/*}/cdn-ingest"
    fi

    # Job pack có thể chạy trên bản config đã resolve extends.
    CDN_CONFIG_FILE="./.build/$BUILD_FOLDER/android/cdn.json"
    if [ ! -f "$CDN_CONFIG_FILE" ]; then
      CDN_CONFIG_FILE="./.build/$BUILD_FOLDER/ios/cdn.json"
    fi
    CDN_REMOTE_URL="$CDN_URL"
    CDN_SVN_FOLDER=""
    if [ -f "$CDN_CONFIG_FILE" ]; then
      if [ -z "$CDN_REMOTE_URL" ] || [ "$CDN_REMOTE_URL" = "Không có" ]; then
        CDN_REMOTE_URL=$(jq -r '.remote // ""' "$CDN_CONFIG_FILE")
      fi
      CDN_SVN_FOLDER=$(jq -r '.svn_folder // ""' "$CDN_CONFIG_FILE")
    fi
    if [ "$CDN_REMOTE_URL" = "Không có" ]; then
      CDN_REMOTE_URL=""
    fi

    TRACKER_TIME=$(date -u +%Y-%m-%dT%H:%M:%SZ)
    TRACKER_SUMMARY="cdnVersion=${CDN_VERSION} cdnUrl=${CDN_REMOTE_URL}"
    set -- \
      --data-urlencode "cdnVersion=${CDN_VERSION}" \
      --data-urlencode "cdnUrl=${CDN_REMOTE_URL}" \
      --data-urlencode "svnFolder=${CDN_SVN_FOLDER}" \
      --data-urlencode "commitSha=${CI_COMMIT_SHA}" \
      --data-urlencode "jobUrl=${CI_JOB_URL}"
  else
    TRACKER_API="$CI_APK_TRACKER_API"
    TRACKER_TIME="$time"
    TRACKER_SUMMARY="apkName=${apkName} scriptVersion=${version} versionCodeIos=${VERSION_CODE_IOS}"
    set -- \
      --data-urlencode "apkName=${apkName}" \
      --data-urlencode "game=${game}" \
      --data-urlencode "location=${location}" \
      --data-urlencode "version=${version}" \
      --data-urlencode "version_code_ios=${VERSION_CODE_IOS}" \
      --data-urlencode "apkUrl=${APK_URL}"
  fi

  if [ -z "$TRACKER_API" ]; then
    echo "[${TRACKER_KIND}-tracker] Skipped: chưa cấu hình API tracker" >&2
    return 0
  fi

  if [ -n "$CI_APK_TRACKER_TOKEN" ]; then
    TRACKER_TOKEN_STATUS="SET"
  else
    TRACKER_TOKEN_STATUS="MISSING"
  fi

  echo "[${TRACKER_KIND}-tracker] Sending build info: api=${TRACKER_API} buildFolder=${BUILD_FOLDER} mode=${TRACKER_MODE} gitBranch=${CI_COMMIT_REF_NAME} ${TRACKER_SUMMARY} jobName=${CI_JOB_NAME} token=${TRACKER_TOKEN_STATUS}" >&2

  TRACKER_RESPONSE=$(curl -sS -X GET "$TRACKER_API" \
    -H "Authorization: Bearer ${CI_APK_TRACKER_TOKEN}" \
    --get "$@" \
    --data-urlencode "buildFolder=${BUILD_FOLDER}" \
    --data-urlencode "mode=${TRACKER_MODE}" \
    --data-urlencode "time=${TRACKER_TIME}" \
    --data-urlencode "gitBranch=${CI_COMMIT_REF_NAME}" \
    --data-urlencode "jobName=${CI_JOB_NAME}" \
    -w "\n%{http_code}" 2>&1)
  TRACKER_CURL_EXIT=$?
  TRACKER_HTTP_STATUS=$(printf '%s\n' "$TRACKER_RESPONSE" | tail -n 1)
  TRACKER_BODY=$(printf '%s\n' "$TRACKER_RESPONSE" | sed '$d')

  echo "[${TRACKER_KIND}-tracker] curl_exit=${TRACKER_CURL_EXIT} http_status=${TRACKER_HTTP_STATUS}" >&2
  if [ -n "$TRACKER_BODY" ]; then
    echo "[${TRACKER_KIND}-tracker] response=${TRACKER_BODY}" >&2
  else
    echo "[${TRACKER_KIND}-tracker] response=<empty>" >&2
  fi

  return 0
}

# Chọn job name để hiển thị: ưu tiên $JOB_NAME_CLI từ CLI, fallback về CI_JOB_NAME
if [ -n "$JOB_NAME_CLI" ]; then
  DISPLAY_JOB_NAME="$JOB_NAME_CLI"
else
  DISPLAY_JOB_NAME="$CI_JOB_NAME"
fi

# Đọc thông tin từ file zunner_build_info.json
RELEASE_LOG_NOTE=""
if is_truthy "$ENABLE_RELEASE_LOG"; then
  RELEASE_LOG_NOTE="
Enable Release Log: <code>Enabled</code>"
fi

if [ -f zunner_build_info.json ]; then
  APK_URL=$(jq -r '.apkUrl // ""' zunner_build_info.json)
  AAB_URL=$(jq -r '.aabUrl // "Không có"' zunner_build_info.json)
  CDN_URL=$(jq -r '.cdn_url // "Không có"' zunner_build_info.json)
  CDN_VERSION=$(jq -r '.version_script // .cdn_version // .version // "Không có"' zunner_build_info.json)
  VERSION_CODE_IOS=$(jq -r '.version_code_ios // ""' zunner_build_info.json)

  if [ -n "$APK_URL" ] || [ -n "$VERSION_CODE_IOS" ]; then
    game="iCá Godot"
    if [ -n "$APK_URL" ]; then
      apkName=$(basename "$APK_URL")
      time=$(basename "$APK_URL" | cut -d'-' -f1)
    else
      apkName=""
      time="" 
    fi
    LOCATION_CONFIG="./.build/$BUILD_FOLDER/android/config.json"
    [ -f "$LOCATION_CONFIG" ] || LOCATION_CONFIG="./.build/$BUILD_FOLDER/ios/config.json"
    location=$(jq -r '.country' "$LOCATION_CONFIG")
    version="$CDN_VERSION"

    # Call add_apk.php API
    send_build_info apk "$3"
  elif [ "$1" = "after" ] && [ "${CI_JOB_STATUS:-success}" = "success" ] && [ -n "$CDN_VERSION" ] && [ "$CDN_VERSION" != "Không có" ]; then
    # Job pack CDN: báo version SVN vừa build về apk tracker.
    send_build_info cdn "$3"
  fi
fi

case $1 in
  start)
    ESCAPED_JOB_NAME=$(escape_html "$DISPLAY_JOB_NAME")
    ESCAPED_BRANCH=$(escape_html "$CI_COMMIT_REF_NAME")
    ESCAPED_COMMIT=$(escape_html "$CI_COMMIT_TITLE")
    ESCAPED_USER=$(escape_html "$GITLAB_USER_NAME")

    TEXT_MESSAGE="🚀 <b>$ESCAPED_JOB_NAME</b> (#$CI_JOB_ID)
• Status: <code>Running</code>
• Branch: <code>$ESCAPED_BRANCH</code>
• Commit: <code>$ESCAPED_COMMIT</code>
• Pipeline: <a href='$CI_PIPELINE_URL'>#$CI_PIPELINE_ID</a>
• Job: <a href='$CI_JOB_URL'>#$CI_JOB_ID</a>
• Trigger by: $ESCAPED_USER$RELEASE_LOG_NOTE"

    send_telegram_message "$TEXT_MESSAGE"
    ;;
  after)
    ESCAPED_JOB_NAME=$(escape_html "$DISPLAY_JOB_NAME")
    ESCAPED_BRANCH=$(escape_html "$CI_COMMIT_REF_NAME")
    ESCAPED_COMMIT=$(escape_html "$CI_COMMIT_TITLE")
    ESCAPED_USER=$(escape_html "$GITLAB_USER_NAME")

    if [ "$CI_JOB_STATUS" = "success" ]; then
      MESSAGE="✅ <b>$ESCAPED_JOB_NAME</b> (#$CI_JOB_ID)
• Status: <code>Success</code>
• Branch: <code>$ESCAPED_BRANCH</code>
• Commit: <code>$ESCAPED_COMMIT</code>
• Pipeline: <a href='$CI_PIPELINE_URL'>#$CI_PIPELINE_ID</a>
• Job: <a href='$CI_JOB_URL'>#$CI_JOB_ID</a>
• Trigger by: $ESCAPED_USER$RELEASE_LOG_NOTE"

      if [ -n "$APK_URL" ] && [ "$APK_URL" != "Không có" ]; then
        # URL trong href không cần escape HTML, chỉ escape text hiển thị
        MESSAGE="$MESSAGE
• APK: <a href='$APK_URL'>APK-$ESCAPED_JOB_NAME</a>"
      fi
      if [ -n "$AAB_URL" ] && [ "$AAB_URL" != "Không có" ]; then
        # URL trong href không cần escape HTML, chỉ escape text hiển thị
        MESSAGE="$MESSAGE
• AAB: <a href='$AAB_URL'>AAB-$ESCAPED_JOB_NAME</a>"
      fi
      if [ -n "$CDN_URL" ] && [ "$CDN_URL" != "Không có" ]; then
        ESCAPED_CDN_URL=$(escape_html "$CDN_URL")
        MESSAGE="$MESSAGE
• CDN Url: <code>$ESCAPED_CDN_URL</code>"
      fi
      if [ -n "$CDN_VERSION" ] && [ "$CDN_VERSION" != "Không có" ]; then
        ESCAPED_CDN_VERSION=$(escape_html "$CDN_VERSION")
        MESSAGE="$MESSAGE
• CDN Version: <code>$ESCAPED_CDN_VERSION</code>"
      fi
      if [ -n "$VERSION_CODE_IOS" ]; then
        ESCAPED_VERSION_CODE_IOS=$(escape_html "$VERSION_CODE_IOS")
        MESSAGE="$MESSAGE
• iOS Version Code: <code>$ESCAPED_VERSION_CODE_IOS</code>"
      fi

      send_telegram_message "$MESSAGE"
    elif [ "$CI_JOB_STATUS" = "canceled" ]; then
      CANCELED_MESSAGE="❌ <b>$ESCAPED_JOB_NAME</b> (#$CI_JOB_ID)
• Status: <code>Canceled</code>
• Branch: <code>$ESCAPED_BRANCH</code>
• Commit: <code>$ESCAPED_COMMIT</code>
• Pipeline: <a href='$CI_PIPELINE_URL'>#$CI_PIPELINE_ID</a>
• Job: <a href='$CI_JOB_URL'>#$CI_JOB_ID</a>
• Trigger by: $ESCAPED_USER$RELEASE_LOG_NOTE"

      send_telegram_message "$CANCELED_MESSAGE"
    else
      FAILED_MESSAGE="❌ <b>$ESCAPED_JOB_NAME</b> (#$CI_JOB_ID)
• Status: <code>Failed</code>
• Branch: <code>$ESCAPED_BRANCH</code>
• Commit: <code>$ESCAPED_COMMIT</code>
• Pipeline: <a href='$CI_PIPELINE_URL'>#$CI_PIPELINE_ID</a>
• Job: <a href='$CI_JOB_URL'>#$CI_JOB_ID</a>
• Trigger by: $ESCAPED_USER$RELEASE_LOG_NOTE"

      send_telegram_message "$FAILED_MESSAGE"
    fi
    ;;
esac
