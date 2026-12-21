#!/usr/bin/env python3
"""Quick 4-point speed check for Muse-Glimmer-1.5-30B INT4-Q4_K on Splash."""
import argparse
import json
import time
import urllib.request


def fetch_status(base_url):
    with urllib.request.urlopen(f"{base_url}/status", timeout=5) as r:
        d = json.loads(r.read())
    return {
        "thermal_state": d.get("thermal_state"),
        "memory_pressure": d.get("memory_pressure"),
        "maximum_context_tokens": d.get("maximum_context_tokens"),
    }


def run_case(base_url, model, label, messages, effort, max_tokens):
    payload = {
        "model": model,
        "messages": messages,
        "reasoning_effort": effort,
        "max_tokens": max_tokens,
        "stream": True,
        "stream_options": {"include_usage": True},
    }
    req = urllib.request.Request(
        f"{base_url}/v1/chat/completions",
        data=json.dumps(payload).encode(),
        headers={"Content-Type": "application/json", "Authorization": "Bearer splash"},
    )
    t0 = time.perf_counter()
    first = None
    usage = None
    with urllib.request.urlopen(req, timeout=300) as r:
        for raw in r:
            line = raw.decode("utf-8", errors="replace").strip()
            if not line.startswith("data: "):
                continue
            body = line[6:]
            if body == "[DONE]":
                break
            obj = json.loads(body)
            if obj.get("usage"):
                usage = obj["usage"]
            choices = obj.get("choices") or []
            if choices:
                delta = choices[0].get("delta") or {}
                if (delta.get("content") or delta.get("reasoning_content")) and first is None:
                    first = time.perf_counter() - t0
    dt = time.perf_counter() - t0
    ptok = (usage or {}).get("prompt_tokens", 0)
    ctok = (usage or {}).get("completion_tokens", 0)
    gen_s = max(dt - (first or 0), 1e-6)
    tps = ctok / gen_s if ctok else 0.0
    prefill_tps = ptok / first if first else 0.0
    st = fetch_status(base_url)
    row = {
        "label": label,
        "effort": effort,
        "prompt_tokens": ptok,
        "completion_tokens": ctok,
        "ttft_s": round(first or 0.0, 2),
        "prefill_tok_s": round(prefill_tps, 1),
        "decode_tok_s": round(tps, 1),
        "thermal_state": st["thermal_state"],
    }
    print(
        f"{label:28s} | in={ptok:5d} out={ctok:3d} | "
        f"TTFT={row['ttft_s']:6.2f}s ({row['prefill_tok_s']:6.1f} p/s) | "
        f"decode={row['decode_tok_s']:5.1f} tok/s | thermal={st['thermal_state']}"
    )
    return row


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--base-url", default="http://127.0.0.1:8001")
    p.add_argument("--model", default="meta-models/Muse-Glimmer-1.5-30B-GGUF:INT4-Q4_K")
    p.add_argument("--out", default=None, help="Optional JSON path to save results.")
    args = p.parse_args()

    start_status = fetch_status(args.base_url)
    print("Start status:", start_status)

    short_code = (
        "def fib(n):\n    a, b = 0, 1\n    for _ in range(n):\n"
        "        a, b = b, a + b\n    return a\n"
    ) * 15
    short_msg = [{"role": "user", "content": short_code + "\nWrite a concise Python docstring and 3 pytest cases for fib(n)."}]

    ctx_16k = "\n".join(
        f"def compute_metric_{i}(xs: list[float]) -> float:\n"
        f'    """Compute weighted statistic {i} over a numeric window."""\n'
        f"    if not xs:\n        return 0.0\n"
        f"    return sum(x * ({i % 7 + 1}) for x in xs) / len(xs)\n"
        for i in range(280)
    )
    m1 = [{"role": "user", "content": ctx_16k + "\nWhich function name has index 142? Answer in one short sentence."}]
    m2 = m1 + [
        {"role": "assistant", "content": "The function with index 142 is compute_metric_142."},
        {"role": "user", "content": "Now write a 20-line Python wrapper that calls compute_metric_142 and compute_metric_200 and returns their difference."},
    ]

    results = [
        run_case(args.base_url, args.model, "short (~700t) low", short_msg, "low", 256),
        run_case(args.base_url, args.model, "short (~700t) high", short_msg, "high", 256),
        run_case(args.base_url, args.model, "16K cold (low)", m1, "low", 192),
        run_case(args.base_url, args.model, "16K cached follow-up (low)", m2, "low", 256),
    ]

    if args.out:
        with open(args.out, "w") as f:
            json.dump({"model": args.model, "start_status": start_status, "results": results}, f, indent=2)
            f.write("\n")


if __name__ == "__main__":
    main()
