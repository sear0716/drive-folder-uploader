#!/usr/bin/env bash
# Installs drive-uploader (and rclone if missing) for the current user. No sudo needed.
#   ./install.sh              install / update
#   ./install.sh --uninstall  remove the command and its schedule (keeps config and logs)
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BIN_DIR="${BIN_DIR:-$HOME/.local/bin}"
TARGET="$BIN_DIR/drive-uploader"

if [ "${1:-}" = "--uninstall" ]; then
  [ -x "$TARGET" ] && "$TARGET" unschedule || true
  rm -f "$TARGET"
  echo "Removed $TARGET. Config (~/.config/drive-uploader) and logs (~/.local/state/drive-uploader) were kept."
  exit 0
fi

[ "$(uname -s)" = "Darwin" ] || echo "warning: built for macOS; uploads work elsewhere but 'schedule' needs launchd."
mkdir -p "$BIN_DIR"
export PATH="$BIN_DIR:/opt/homebrew/bin:/usr/local/bin:$PATH"

if command -v rclone >/dev/null 2>&1; then
  echo "rclone found: $(command -v rclone)"
elif command -v brew >/dev/null 2>&1; then
  echo "Installing rclone with Homebrew..."
  brew install rclone
else
  echo "Installing rclone from rclone.org into $BIN_DIR ..."
  case "$(uname -m)" in arm64) arch=arm64;; x86_64) arch=amd64;; *) echo "unsupported CPU $(uname -m)"; exit 1;; esac
  os=osx; [ "$(uname -s)" = "Linux" ] && os=linux
  tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
  curl -fsSL "https://downloads.rclone.org/rclone-current-$os-$arch.zip" -o "$tmp/rclone.zip"
  unzip -q "$tmp/rclone.zip" -d "$tmp"
  install -m 755 "$tmp"/rclone-*-"$os"-"$arch"/rclone "$BIN_DIR/rclone"
  echo "rclone installed: $("$BIN_DIR/rclone" version | head -1)"
fi

install -m 755 "$HERE/scripts/drive-uploader" "$TARGET"
echo "Installed $TARGET"

if ! grep -qs ".local/bin" "$HOME/.zshrc" 2>/dev/null && [ "$BIN_DIR" = "$HOME/.local/bin" ]; then
  echo
  echo "Add it to your PATH (one time):"
  echo "  echo 'export PATH=\"\$HOME/.local/bin:\$PATH\"' >> ~/.zshrc && source ~/.zshrc"
fi
echo
echo "Next step: drive-uploader setup"
