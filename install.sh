#!/usr/bin/env bash
set -euo pipefail

# Install Splash, OpenCode, a macOS LaunchAgent for Muse-Glimmer-1.5-30B INT4-Q4_K
# (port 8001, --idle-release 15m), and the OpenCode local-only config.

REPO_DIR="$(cd "$(dirname "$0")" && pwd)"
PORT="${SPLASH_PORT:-8001}"
IDLE_RELEASE="${SPLASH_IDLE_RELEASE:-15m}"
PLIST_LABEL="com.local.splash-glimmer"
PLIST_PATH="${HOME}/Library/LaunchAgents/${PLIST_LABEL}.plist"
LOG_PATH="${HOME}/Library/Logs/splash-glimmer.log"
BIN_PATH="${HOME}/.local/bin/run-glimmer"
OPENCODE_CFG="${HOME}/.config/opencode/opencode.json"

if [[ "$(uname -s)" != "Darwin" ]]; then
  echo "Error: this installer targets macOS (Apple Silicon)." >&2
  exit 1
fi

if ! command -v brew >/dev/null 2>&1; then
  echo "Error: Homebrew is required (https://brew.sh)." >&2
  exit 1
fi

if ! command -v splash >/dev/null 2>&1; then
  echo "Installing Splash via Homebrew..."
  brew install incoai/tap/splash
fi

if ! command -v opencode >/dev/null 2>&1; then
  echo "Installing OpenCode via Homebrew..."
  brew install opencode
fi

mkdir -p "${HOME}/.local/bin" "${HOME}/Library/LaunchAgents" "${HOME}/Library/Logs" "${HOME}/.config/opencode"

cp "${REPO_DIR}/run-glimmer.sh" "${BIN_PATH}"
chmod +x "${BIN_PATH}"

cat > "${PLIST_PATH}" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key>
  <string>${PLIST_LABEL}</string>

  <key>ProgramArguments</key>
  <array>
    <string>/bin/bash</string>
    <string>${BIN_PATH}</string>
    <string>--port</string>
    <string>${PORT}</string>
    <string>--idle-release</string>
    <string>${IDLE_RELEASE}</string>
  </array>

  <key>EnvironmentVariables</key>
  <dict>
    <key>PATH</key>
    <string>/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin</string>
    <key>HOME</key>
    <string>${HOME}</string>
  </dict>

  <key>RunAtLoad</key>
  <true/>

  <key>KeepAlive</key>
  <true/>

  <key>StandardOutPath</key>
  <string>${LOG_PATH}</string>

  <key>StandardErrorPath</key>
  <string>${LOG_PATH}</string>
</dict>
</plist>
EOF

if [[ -f "${OPENCODE_CFG}" ]]; then
  BACKUP="${OPENCODE_CFG}.bak.$(date +%Y%m%d-%H%M%S)"
  cp "${OPENCODE_CFG}" "${BACKUP}"
  echo "Backed up existing OpenCode config to ${BACKUP}"
fi

sed "s|http://127.0.0.1:8001/v1|http://127.0.0.1:${PORT}/v1|g" "${REPO_DIR}/opencode.json" > "${OPENCODE_CFG}"

UID_NUM="$(id -u)"
launchctl bootout "gui/${UID_NUM}/${PLIST_LABEL}" 2>/dev/null || true
launchctl bootstrap "gui/${UID_NUM}" "${PLIST_PATH}"

cat <<EOF

Installed and started ${PLIST_LABEL} on http://127.0.0.1:${PORT} (--idle-release ${IDLE_RELEASE}).

First boot downloads meta-models/Muse-Glimmer-1.5-30B-GGUF:INT4-Q4_K (~15.7 GB)
and meta-models/Muse-Glimmer-1.5-30B-assistant (~5.5 GB), then calibrates the
Apple Neural Engine FFN split (~2-3 min once).

Watch progress:
  tail -f "${LOG_PATH}"

Verify once ready:
  curl -s http://127.0.0.1:${PORT}/health
  opencode models
EOF
