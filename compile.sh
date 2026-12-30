#!/usr/bin/env bash

# ==============================================================================
# compile.sh — BLISS BUILD PIPELINE (sync, keys, blissify per variant, upload)
# Sourced by the entry scripts after the other shared libs. compile_rom returns 0/1.
# Builds every variant in BUILD_VARIANTS in one run, from the same tree.
# ==============================================================================

REPO_MANIFEST_URL="https://github.com/BlissRoms/stable_releases"
REPO_MANIFEST_BRANCH="refs/tags/v20.2-stable-xylobium"
MANIFEST_LOCAL_REPO="https://github.com/Justadeayo/Manifest.git"
MANIFEST_LOCAL_BRANCH="${MANIFEST_LOCAL_BRANCH:-xylobium}"

# Variants built in one run, in order. vanilla first: the OTA feed points at it.
BUILD_VARIANTS="${BUILD_VARIANTS:-vanilla gapps}"

OUT_DIR="out/target/product/${DEVICE}"
JOBS="${JOBS:-23}"
BUILD_LOG="${PROGRESS_DIR}/build.log"

build_variant() {
  local variant="$1" flags BUILD_OK=0 compile_start compile_time status_line
  case "${variant}" in
    vanilla) flags="-v" ;;
    gapps)   flags="-g -d" ;;
    *) echo "❌ Unknown variant: ${variant}" >&2; return 1 ;;
  esac
  export ROM_VARIANT="${variant}"

  progress_task "Compiling ${variant}"
  compile_start="$(date +%s)"
  if ( . build/envsetup.sh && blissify ${flags} "${DEVICE}" ) 2>&1 | tee "${PROGRESS_DIR}/build-${variant}.log"; then
    BUILD_OK=1
  fi
  compile_time="$(_fmt $(( $(date +%s) - compile_start )))"

  upload_artifacts

  echo "ROM LINK (${variant}): ${ROM_LINK}"
  echo "ROM SHA (${variant}): ${ROM_SHA}"

  if [ "${BUILD_OK}" -eq 1 ]; then
    status_line="✅ <b>${variant} build finished</b>"
  else
    status_line="❌ <b>${variant} build failed</b>"
  fi

  progress_finish "${status_line}
⏱ Compile time: <code>${compile_time}</code>
📏 Size: <code>${ROM_SIZE}</code>
🔑 ${KEY_STATUS}
🧰 Recovery: ${RECOVERY_LINK:-not uploaded}
⏰ Finished at: $(get_wat_time)

${RESULT_LINE}"

  [ "${BUILD_OK}" -eq 1 ] || return 1
  if [ "${SKIP_UPLOAD:-0}" != "1" ] && [ -z "${ROM_LINK}" ] && [ -z "${GOFILE_LINK}" ]; then
    return 1
  fi
  return 0
}

compile_rom() {
  banner "${ROM_NAME}" "${DEVICE}" "${REPO_MANIFEST_BRANCH}"
  progress_start "${ROM_NAME} (Android 17) build" "${DEVICE}" "${BUILD_LOG}"

  run_step "Initializing repository" repo init -u "${REPO_MANIFEST_URL}" -b "${REPO_MANIFEST_BRANCH}" --git-lfs
  rm -rf .repo/local_manifests
  run_step "Fetching local device manifests" git clone --depth=1 -b "${MANIFEST_LOCAL_BRANCH}" "${MANIFEST_LOCAL_REPO}" .repo/local_manifests
  run_step "Syncing sources" repo sync -c --force-sync --force-remove-dirty --no-tags --no-clone-bundle --prune -j"${JOBS}"

  progress_task "Checking release keys"
  setup_signing_keys

  export LC_ALL="C.UTF-8"
  export R8_MAX_HEAP_SIZE=8192M
  export NINJA_ARGS="-k 0"

  local variant overall=0
  for variant in ${BUILD_VARIANTS}; do
    build_variant "${variant}" || overall=1
  done
  return "${overall}"
}
