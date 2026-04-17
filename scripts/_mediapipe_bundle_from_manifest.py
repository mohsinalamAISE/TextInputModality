#!/usr/bin/env python3
"""MediaPipe-only entry: build .task from a JSON manifest (avoids LLVM clash with litert-torch)."""

from __future__ import annotations

import json
import sys

from mediapipe.tasks.python.genai import bundler


def main() -> None:
    if len(sys.argv) != 2:
        print("Usage: python _mediapipe_bundle_from_manifest.py MANIFEST.json", file=sys.stderr)
        sys.exit(2)
    with open(sys.argv[1], encoding="utf-8") as f:
        m = json.load(f)

    optional = {
        k: m[k]
        for k in (
            "tflite_embedder",
            "tflite_per_layer_embedder",
            "tflite_vision_encoder",
            "tflite_vision_adapter",
            "prompt_prefix_user",
            "prompt_suffix_user",
            "prompt_prefix_model",
            "prompt_suffix_model",
            "prompt_prefix_system",
            "prompt_suffix_system",
            "system_prompt",
            "user_role_token",
            "system_role_token",
            "model_role_token",
            "end_role_token",
        )
        if m.get(k)
    }

    cfg = bundler.BundleConfig(
        tflite_model=m["tflite_model"],
        tokenizer_model=m["tokenizer_model"],
        start_token=m.get("start_token", ""),
        stop_tokens=m["stop_tokens"],
        output_filename=m["output_filename"],
        **optional,
    )
    bundler.create_bundle(cfg)
    print("Wrote:", cfg.output_filename)


if __name__ == "__main__":
    main()
