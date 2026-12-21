#!/usr/bin/env bash
set -euo pipefail

# Stop and remove the Muse-Glimmer-1.5-30B Splash LaunchAgent and launcher.
# Pass --purge-cache to also delete the downloaded Hugging Face model and draft.

PLIST_LABEL="com.local.splash-glimmer"
PLIST_PATH="${HOME}/Library/LaunchAgents/${PLIST_LABEL}.plist"
LOG_PATH="${HOME}/Library/Logs/splash-glimmer.log"
BIN_PATH="${HOME}/.local/bin/run-glimmer"

PURGE=0
for arg in "$@"; do
  if [[ "$arg" == "--purge-cache" ]]; then
    PURGE=1
  fi
done

UID_NUM="$(id -u)"
launchctl bootout "gui/${UID_NUM}/${PLIST_LABEL}" 2>/dev/null || true
rm -f "${PLIST_PATH}" "${BIN_PATH}" "${LOG_PATH}"

echo "Removed ${PLIST_LABEL}, ${BIN_PATH}, and ${LOG_PATH}."
echo "OpenCode config left at ${HOME}/.config/opencode/opencode.json (edit or restore a backup if needed)."

if [[ "${PURGE}" -eq 1 ]]; then
  rm -rf \
    "${HOME}/.cache/huggingface/hub/models--meta-models--Muse-Glimmer-1.5-30B-GGUF" \
    "${HOME}/.cache/huggingface/hub/models--meta-models--Muse-Glimmer-1.5-30B-assistant"
  echo "Deleted cached Muse-Glimmer-1.5-30B GGUF and assistant draft from ~/.cache/huggingface/hub."
else
  echo "Cached weights kept in ~/.cache/huggingface/hub (re-run with --purge-cache to delete them)."
fi
