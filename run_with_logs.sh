#!/usr/bin/env bash
# ==============================================================================
# run_with_logs.sh — runs one build entry script unchanged, saves the full log,
# and sends it to the Telegram chat in .secrets.env when the run ends.
#
# Usage (from the build folder):
#   bash run_with_logs.sh                      # runs build_derpfest.sh
#   bash run_with_logs.sh build.sh             # runs build.sh
#   bash run_with_logs.sh builds.sh            # runs builds.sh (both trees)
# ==============================================================================

TARGET="${1:-build_derpfest.sh}"
BUILD_SCRIPT="${BUILD_SCRIPT:-$(pwd)/${TARGET}}"
LOG_FILE="$(pwd)/build-$(date +%Y%m%d-%H%M%S).log"
SPLIT_SIZE=45M   # Telegram bot uploads are capped at 50 MB per file

[ -f "${BUILD_SCRIPT}" ] || { echo "❌ Build script not found: ${BUILD_SCRIPT}"; exit 2; }

# Load Telegram credentials (TELEGRAM_BOT_TOKEN, TELEGRAM_CHAT_ID)
if [ -f "$(pwd)/.secrets.env" ]; then
  source "$(pwd)/.secrets.env"
else
  echo "⚠️ .secrets.env not found — the log will be saved but not sent to Telegram."
fi

tg_doc() {
  local file="$1" caption="$2"
  [ -n "${TELEGRAM_BOT_TOKEN:-}" ] && [ -n "${TELEGRAM_CHAT_ID:-}" ] || return 1
  curl -sS -X POST "https://api.telegram.org/bot${TELEGRAM_BOT_TOKEN}/sendDocument" \
    -F "chat_id=${TELEGRAM_CHAT_ID}" \
    -F "caption=${caption}" \
    -F "document=@${file}" >/dev/null
}

send_log() {
  local rc="$1" status tmpdir gz part i total

  if [ "${rc}" -eq 0 ]; then status="✅ Build finished successfully"
  else status="❌ Build failed (exit code ${rc})"; fi

  [ -s "${LOG_FILE}" ] || { echo "⚠️ Log file is empty, nothing to send."; return 0; }

  tmpdir="$(mktemp -d)"
  gz="${tmpdir}/$(basename "${LOG_FILE}").gz"
  gzip -c "${LOG_FILE}" > "${gz}"

  # Split into Telegram-sized parts if needed
  split -b "${SPLIT_SIZE}" -d -a 2 "${gz}" "${gz}.part."
  total=$(ls "${gz}".part.* | wc -l)

  i=0
  for part in "${gz}".part.*; do
    i=$((i + 1))
    tg_doc "${part}" "${status}
📄 Log part ${i}/${total}
⏰ $(TZ=Africa/Lagos date +'%Y-%m-%d %H:%M:%S WAT')" \
      || echo "⚠️ Could not send log part ${i}/${total} to Telegram."
  done

  rm -rf "${tmpdir}"
}

echo "=== Running ${TARGET} — log: ${LOG_FILE} ==="

# Run the build script, showing output on screen and writing it to the log
bash "${BUILD_SCRIPT}" 2>&1 | tee -a "${LOG_FILE}"
RC=${PIPESTATUS[0]}

echo "=== ${TARGET} exited with code ${RC} ==="
send_log "${RC}"
exit "${RC}"
