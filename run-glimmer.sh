#!/usr/bin/env bash
set -euo pipefail

# Serve meta-models/Muse-Glimmer-1.5-30B-GGUF:INT4-Q4_K via Splash 1.9.0.
# Defaults to --language-only and port 8001 with Splash's automatic memory and
# context budget plus the official DFlash-2 assistant draft.
# Pass --with-vision to load the vision projector.
# Any extra flags are forwarded directly to `splash serve`.

VISION_FLAG=(--language-only)
EXTRA_ARGS=()
for arg in "$@"; do
  if [[ "$arg" == "--with-vision" ]]; then
    VISION_FLAG=()
  else
    EXTRA_ARGS+=("$arg")
  fi
done

CONTEXT_ARGS=()
if [[ -n "${SPLASH_MAX_CONTEXT:-}" ]]; then
  CONTEXT_ARGS=(--max-context "${SPLASH_MAX_CONTEXT}")
fi

exec splash serve \
  --model meta-models/Muse-Glimmer-1.5-30B-GGUF:INT4-Q4_K \
  --max-cache-disk 8G \
  --cache-history-spacing 4K \
  --persistent-cache \
  --port "${SPLASH_PORT:-8001}" \
  ${CONTEXT_ARGS[@]+"${CONTEXT_ARGS[@]}"} \
  ${VISION_FLAG[@]+"${VISION_FLAG[@]}"} \
  ${EXTRA_ARGS[@]+"${EXTRA_ARGS[@]}"}
