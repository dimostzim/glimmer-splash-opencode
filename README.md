# Muse-Glimmer-1.5-30B (INT4-Q4_K) with Splash + OpenCode on Apple Silicon

Setup scripts, OpenCode config, and measured M4 32 GB speeds for running [`meta-models/Muse-Glimmer-1.5-30B-GGUF:INT4-Q4_K`](https://huggingface.co/meta-models/Muse-Glimmer-1.5-30B-GGUF) locally via **Splash 1.9.0** and **OpenCode** (CLI or inside T3 Code).

## Requirements

- macOS on Apple Silicon (32 GB+ unified memory recommended)
- [Homebrew](https://brew.sh)
- ~25 GB free disk space (~15.7 GB model + ~5.5 GB official DFlash-2 assistant draft)

## Setup

Clone the repository and run the installer:

```sh
git clone https://github.com/dimostzim/glimmer-splash-opencode.git
cd glimmer-splash-opencode
./install.sh
```

What `install.sh` does:
1. Installs `incoai/tap/splash` and `opencode` via Homebrew if missing.
2. Installs `run-glimmer.sh` to `~/.local/bin/run-glimmer` (defaults to `--language-only`, port `8001`, persistent prefix cache, and the official DFlash-2 assistant draft).
3. Creates and starts a macOS `LaunchAgent` (`com.local.splash-glimmer`) with `--idle-release 15m` — weights unload from RAM to ~140 MB after 15 minutes idle and reload automatically (~6 s) on the next request.
4. Writes `~/.config/opencode/opencode.json` (backing up any existing file first) with `enabled_providers: ["splash-glimmer"]` so unavailable/cloud models stay hidden. Default reasoning effort is `high` for main chat (`build`, `plan`) and `low` for subagents (`explore`, `general`, `compaction`, `title`).

First boot downloads the weights and runs a one-time Apple Neural Engine FFN calibration (~2–3 min). Watch startup logs with:

```sh
tail -f ~/Library/Logs/splash-glimmer.log
```

## Verify

```sh
curl -s http://127.0.0.1:8001/health
opencode models
opencode run --standalone --archived --auto "Say hello in one sentence."
```

`opencode models` should show only:

```text
splash-glimmer/meta-models/Muse-Glimmer-1.5-30B-GGUF:INT4-Q4_K
```

## Measured Benchmarks (Apple M4 32 GB)

Measured on a fanless MacBook Air (`Mac16,12`, Apple M4 10-core GPU, 32 GB unified memory, macOS 27.2.1, Splash 1.9.0, `--language-only`):

- **Load time:** `5.96 s` (`memory_pressure: normal`)
- **In-RAM max context:** `847,761` tokens
- **Apple Neural Engine FFN split:** `67.4 ms` vs `242.7 ms` GPU-only per 1024-row layer (~3.6x faster FFN prefill)

| Test | Input tokens | Cached | TTFT | Prefill | Decode | DFlash-2 | Thermal |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| Short coding (`low`) | 722 | 0 | 4.9 s | 147.5 tok/s | **23.2 tok/s** | 4.6 tok/cycle | `nominal` |
| Short coding (`high`) | 722 | 0 | 5.0 s | 145.1 tok/s | **20.7 tok/s** | 4.2 tok/cycle | `nominal` |
| 16K cold (`low`) | 15,286 | 0 | 115.3 s | 132.6 tok/s | **16.0 tok/s** | 4.6 tok/cycle | `fair` |
| 16K cached follow-up (`low`) | 15,332 | 15,264 | **2.4 s** | — | **12.9 tok/s** | 4.2 tok/cycle | `fair` |

In a live `opencode run` tool-calling test (`13,031` cold input tokens, 12 tools), cold turn 1 took `118.9 s` TTFT at `19.0 tok/s` (`5.9 tok/cycle`); cached follow-up turns (`13,169`–`16,468` tokens) ran at `4.3`–`10.3 s` TTFT and `11.4`–`20.7 tok/s` (`3.7`–`5.5 tok/cycle`).

Run the same quick check locally:

```sh
python3 scripts/benchmark_quick.py
```

## Uninstall

```sh
./uninstall.sh                 # stops and removes LaunchAgent + launcher (keeps cached weights)
./uninstall.sh --purge-cache   # also deletes the cached GGUF and assistant draft (~21 GB)
```

## Files

- `install.sh` — macOS installer for Splash, LaunchAgent, and OpenCode config
- `uninstall.sh` — removes the LaunchAgent and launcher (optional `--purge-cache`)
- `run-glimmer.sh` — foreground launcher (`--language-only` by default; pass `--with-vision` for images)
- `opencode.json` — local-only OpenCode configuration template
- `scripts/benchmark_quick.py` — 4-point short + 16K cold/cached benchmark script
- `results/benchmark_m4_32gb.json` — raw measured results from Apple M4 32 GB
