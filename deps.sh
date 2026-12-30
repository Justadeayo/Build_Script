#!/usr/bin/env bash

# ==============================================================================
# deps.sh — DEPENDENCY INSTALL for BlissRoms xylobium
# Installs whatever the Bliss README asks for that is missing: apt packages,
# Java 21 or newer, and the repo tool. 
# Never aborts the build: if an install fails, it prints a message and carries on.
# ==============================================================================

BLISS_APT_PKGS="git-core gnupg flex bison gperf build-essential zip curl jq \
zlib1g-dev gcc-multilib g++-multilib libc6-dev-i386 lib32ncurses-dev \
x11proto-core-dev libx11-dev lib32z-dev ccache libgl1-mesa-dev \
libxml2-utils xsltproc unzip squashfs-tools python3 python3-mako libssl-dev \
ninja-build lunzip syslinux syslinux-utils gettext genisoimage bc \
xorriso xmlstarlet git-lfs rsync openssh-client openssl"

_sudo() {
  if [ "$(id -u)" -eq 0 ]; then "$@"; else sudo -n "$@"; fi
}

_java_major() {
  local line
  line="$(java -version 2>&1 | grep 'version "' | head -1)"
  printf '%s' "${line}" | sed -n 's/.*version "\([0-9]*\).*/\1/p'
}

_install_apt() {
  local missing="" pkg
  command -v apt-get >/dev/null 2>&1 || { echo "⚠️ apt-get not found — install the Bliss packages manually."; return 0; }
  for pkg in ${BLISS_APT_PKGS}; do
    dpkg -s "${pkg}" >/dev/null 2>&1 || missing="${missing} ${pkg}"
  done
  [ -z "${missing}" ] && return 0
  echo "📦 Installing missing packages:${missing}"
  _sudo apt-get update -qq || echo "⚠️ apt-get update failed."
  _sudo env DEBIAN_FRONTEND=noninteractive apt-get install -y -qq ${missing} \
    || echo "⚠️ Some packages could not be installed; continuing."
}

_install_java() {
  local major
  major="$(_java_major)"
  if [ -n "${major}" ] && [ "${major}" -ge 21 ]; then
    return 0
  fi
  echo "☕ Installing OpenJDK 21 (found: ${major:-none})"
  _sudo env DEBIAN_FRONTEND=noninteractive apt-get install -y -qq openjdk-21-jdk \
    || { echo "⚠️ Could not install openjdk-21-jdk; continuing."; return 0; }
  # Point java/javac at 21 if more than one JDK is present.
  if command -v update-alternatives >/dev/null 2>&1; then
    local jdk21
    jdk21="$(ls -d /usr/lib/jvm/*21* 2>/dev/null | head -1)"
    if [ -n "${jdk21}" ] && [ -x "${jdk21}/bin/java" ]; then
      _sudo update-alternatives --set java "${jdk21}/bin/java" 2>/dev/null || true
      _sudo update-alternatives --set javac "${jdk21}/bin/javac" 2>/dev/null || true
    fi
  fi
}

_install_repo() {
  command -v repo >/dev/null 2>&1 && return 0
  echo "🔧 Installing repo to ~/bin"
  mkdir -p "${HOME}/bin"
  if curl -fsSL https://storage.googleapis.com/git-repo-downloads/repo -o "${HOME}/bin/repo"; then
    chmod a+x "${HOME}/bin/repo"
    export PATH="${HOME}/bin:${PATH}"
  else
    echo "⚠️ Could not download repo; continuing."
  fi
}

check_deps() {
  _install_apt
  _install_java
  _install_repo
  command -v git-lfs >/dev/null 2>&1 && git lfs install --skip-repo >/dev/null 2>&1 || true
  free -h || true
  return 0
}
