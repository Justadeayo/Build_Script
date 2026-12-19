#!/usr/bin/env bash

# ==============================================================================
# deps.sh — DEPENDENCY CHECK (warn only, no install)
# ==============================================================================

check_deps() {
  local tool
  for tool in curl jq openssl git bc flex bison rsync zip unzip ssh; do
    command -v "$tool" >/dev/null 2>&1 || echo "⚠️ Warning: $tool is not installed"
  done

  if ! command -v repo >/dev/null 2>&1; then
    echo "⚠️ 'repo' not found on PATH — expected to be preinstalled in build image."
    echo "Probably you have to pause and install it manually before continuing."
  fi

  free -h || true
}
