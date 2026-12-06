#!/usr/bin/env bash
# RonBD bootstrap installer.
#   curl -fsSL https://raw.githubusercontent.com/rony53/ronbd-releases/main/install.sh | sudo bash
#   curl -fsSL https://raw.githubusercontent.com/rony53/ronbd-releases/main/install.sh | sudo bash -s -- --hostname panel.example.com
#
# This script is intentionally tiny. It only: checks the OS, downloads the signed release,
# verifies it, and hands over to `ronbd-agent install` (Go code, unit-tested).
# Review it before piping to bash, or use the manual steps in docs/install-guide.md.
set -euo pipefail

REPO_RAW="${RONBD_RAW_URL:-https://raw.githubusercontent.com/rony53/ronbd-releases/main}"
RONBD_BASE_URL="${RONBD_BASE_URL:-https://github.com/rony53/ronbd-releases/releases/latest/download}"
# Releases are signed with OpenSSH keys (see docs/updates.md). The public keys come from the
# release_signers file next to this script in the ronbd-releases repository.

LOCAL_TARBALL=""
PASSTHRU=()
while [ $# -gt 0 ]; do
  case "$1" in
    --local) LOCAL_TARBALL="${2:?--local needs a path}"; shift 2 ;;   # install from an already-built tarball
    *) PASSTHRU+=("$1"); shift ;;
  esac
done

die() { echo "install.sh: $*" >&2; exit 1; }
[ "$(id -u)" -eq 0 ] || die "run as root (use sudo)"
[ "$(uname -s)" = "Linux" ] || die "Linux only"

case "$(uname -m)" in
  x86_64|amd64)  ARCH=amd64 ;;
  aarch64|arm64) ARCH=arm64 ;;
  *) die "unsupported architecture $(uname -m)" ;;
esac

. /etc/os-release 2>/dev/null || die "cannot read /etc/os-release"
case "${ID:-}" in
  ubuntu|debian|almalinux|rocky) : ;;
  *) die "unsupported distribution '${ID:-unknown}' (supported: Ubuntu 24.04+, Debian 13+, AlmaLinux/Rocky 9+)" ;;
esac

command -v systemctl >/dev/null || die "systemd is required"

WORK="$(mktemp -d /tmp/ronbd-install.XXXXXX)"
trap 'rm -rf "$WORK"' EXIT
chmod 700 "$WORK"

if [ -n "$LOCAL_TARBALL" ]; then
  [ -f "$LOCAL_TARBALL" ] || die "no such file: $LOCAL_TARBALL"
  cp "$LOCAL_TARBALL" "$WORK/ronbd.tar.gz"
  echo "Using local tarball (signature check skipped for --local)."
else
  [ "$ARCH" = "amd64" ] || die "releases are built for x86_64 only"
  command -v ssh-keygen >/dev/null || die "ssh-keygen (openssh-client) is required to verify the download"
  command -v sha256sum >/dev/null || die "sha256sum is required"
  dl() { curl -fsSL --proto '=https' --tlsv1.2 -o "$2" "$1"; }
  echo "Downloading the latest signed release ..."
  dl "${RONBD_BASE_URL}/release.json"     "$WORK/release.json"
  dl "${RONBD_BASE_URL}/release.json.sig" "$WORK/release.json.sig"
  dl "${REPO_RAW}/release_signers"        "$WORK/release_signers"
  ssh-keygen -Y verify -f "$WORK/release_signers" -I releases@ronbd -n ronbd-release \
    -s "$WORK/release.json.sig" < "$WORK/release.json" >/dev/null 2>&1 \
    || die "signature verification FAILED - aborting"
  WANT_SHA="$(sed -n 's/.*"sha256":"\([0-9a-f]\{64\}\)".*/\1/p' "$WORK/release.json")"
  [ -n "$WANT_SHA" ] || die "release.json has no sha256"
  dl "${RONBD_BASE_URL}/ronbd-linux-amd64.tar.gz" "$WORK/ronbd.tar.gz"
  [ "$(sha256sum "$WORK/ronbd.tar.gz" | cut -d' ' -f1)" = "$WANT_SHA" ] || die "download does not match the signed checksum - aborting"
  echo "Signature OK."
fi

mkdir "$WORK/pkg"
tar -xzf "$WORK/ronbd.tar.gz" -C "$WORK/pkg" --no-same-owner
for b in ronbd-api ronbd-agent ronbdctl; do
  [ -x "$WORK/pkg/$b" ] || die "release is missing $b"
done

exec "$WORK/pkg/ronbd-agent" install --bin-dir "$WORK/pkg" "${PASSTHRU[@]}"
