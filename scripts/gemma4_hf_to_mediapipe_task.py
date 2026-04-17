#!/usr/bin/env python3
"""
HF Gemma 4 (e.g. Gemma4ForConditionalGeneration) -> LiteRT Torch export -> MediaPipe .task

1) Runs LiteRT Torch `export_hf` in-process (imports litert_torch only — do not import mediapipe here).
2) Writes a manifest JSON and spawns a child process that imports mediapipe only (LLVM option clash workaround).

Example:
  source .convert-venv/bin/activate
  export HF_MODEL="/path/to/gemma-4-transformers-gemma-4-e2b-it-v1"
  python scripts/gemma4_hf_to_mediapipe_task.py \\
    --hf-model "$HF_MODEL" \\
    --output-dir ./gemma4_export_out \\
    --task-filename gemma-4-e2b-it.task

If the shell prints ``zsh: killed`` (no Python traceback), macOS likely OOM-killed the
process during LiteRT conversion. Prefer ``--prefill-lengths 256`` first, add ``2048``
only on a machine with plenty of free RAM; try ``--experimental-lightweight-conversion``.

If you see ``LLVM ERROR: IO failure on output stream: No space left on device``, the
volume holding ``--output-dir`` ran out of disk space. This export writes several
multi-gigabyte ``.tflite`` files (prefill/decode, embedder, per-layer embedder for
E2B-style configs). Aim for **tens of gigabytes free** on that volume, use an external
drive for ``--output-dir`` if needed, and delete a **failed** ``gemma4_litert_export``
folder before retrying to reclaim space.

Docs: https://ai.google.dev/gemma/docs/conversions/hf-to-mediapipe-task
LiteRT export: https://github.com/google-ai-edge/litert-torch
"""

from __future__ import annotations

import argparse
import dataclasses
import json
import os
import shutil
import subprocess
import sys
from pathlib import Path


def _stop_tokens_for_bundler(tokenizer) -> list[str]:
    """Bundling requires non-empty stop_tokens valid in SentencePiece."""
    stops: list[str] = []
    eos_ids = tokenizer.eos_token_id
    if eos_ids is None:
        eos_ids = []
    elif isinstance(eos_ids, int):
        eos_ids = [eos_ids]
    for tid in eos_ids:
        t = tokenizer.convert_ids_to_tokens(tid)
        if isinstance(t, str) and t and t not in stops:
            stops.append(t)
    if tokenizer.eos_token and tokenizer.eos_token not in stops:
        stops.append(tokenizer.eos_token)
    if not stops:
        stops = ["<eos>"]
    return stops


def _ensure_sentencepiece_for_bundler(
    export_tokenizer_path: str | None,
    hf_model: str,
    work_dir: str,
) -> str:
    """MediaPipe bundler expects SentencePiece; HF export may leave tokenizer.json."""
    out = os.path.join(work_dir, "tokenizer_for_mediapipe.model")
    if export_tokenizer_path and export_tokenizer_path.endswith(
        ("tokenizer.model", ".model", ".spm")
    ):
        return export_tokenizer_path

    from litert_torch.generative.tools import tokenizer_to_sentencepiece_lib as tokenizer_lib
    import transformers

    tok = transformers.AutoTokenizer.from_pretrained(hf_model, trust_remote_code=True)
    blob = tokenizer_lib.convert(tok)
    with open(out, "wb") as f:
        f.write(blob)
    return out


def _run_litert_export(
    hf_model: str,
    output_dir: str,
    prefill_lengths: list[int],
    cache_length: int,
    quantization_recipe: str | None,
    export_vision_encoder: bool,
    trust_remote_code: bool,
    use_jinja_template: bool,
    experimental_lightweight_conversion: bool,
    export_additional_models: bool,
):
    """Mirror litert_torch.generative.export_hf.export.export without mediapipe."""
    import warnings

    from litert_torch.generative.export_hf.core import export_lib
    from litert_torch.generative.export_hf.core import exportable_module
    from litert_torch.generative.export_hf.core import exportable_module_config
    from litert_torch.generative.export_hf import export as export_mod

    ExportTask = exportable_module_config.ExportTask

    os.makedirs(output_dir, exist_ok=True)
    keep_temporary_files = True
    work_dir = output_dir

    export_config = exportable_module.ExportableModuleConfig(
        model=hf_model,
        output_dir=output_dir,
        work_dir=work_dir,
        task=ExportTask.IMAGE_TEXT_TO_TEXT,
        keep_temporary_files=keep_temporary_files,
        trust_remote_code=trust_remote_code,
        prefill_lengths=prefill_lengths,
        cache_length=cache_length,
        quantization_recipe=quantization_recipe,
        enable_dynamic_shape=False,
        use_jinja_template=use_jinja_template,
        bundle_litert_lm=False,
        export_vision_encoder=export_vision_encoder,
        experimental_lightweight_conversion=experimental_lightweight_conversion,
    )

    if not export_vision_encoder:
        export_config = dataclasses.replace(
            export_config,
            externalize_embedder=True,
            single_token_embedder=True,
        )

    export_config.print_summary()

    export_tasks = []
    export_tasks.append(export_lib.export_text_prefill_decode_model)
    if export_config.externalize_embedder:
        export_tasks.append(export_lib.export_embedder_model)
    if export_config.split_cache:
        export_tasks.append(export_lib.export_auxiliary_model)
    if export_additional_models:
        export_tasks.append(export_lib.export_additional_models)
    if export_config.export_vision_encoder:
        export_tasks.append(export_lib.export_vision_encoder_models)
    export_tasks.append(export_lib.export_tokenizer)

    with warnings.catch_warnings():
        warnings.filterwarnings(
            "ignore",
            category=FutureWarning,
            message=r".*isinstance\(treespec, LeafSpec\)` is deprecated.*",
        )
        warnings.filterwarnings(
            "ignore",
            category=FutureWarning,
            message=r".*treespec\.children_specs` is deprecated.*",
        )
        exported = export_mod.run_export_tasks(export_tasks, export_config)

    return exported, export_config


def main() -> None:
    p = argparse.ArgumentParser(description="Gemma 4 HF -> LiteRT export -> MediaPipe .task")
    p.add_argument(
        "--hf-model",
        default=os.environ.get("HF_MODEL", ""),
        help="Path to local HF model dir (or set HF_MODEL).",
    )
    p.add_argument(
        "--output-dir",
        default="./gemma4_litert_export",
        help=(
            "Writable directory for TFLite artifacts and manifest. Use a volume with "
            "many GiB free (exports can exceed 20–40 GB peak including intermediates)."
        ),
    )
    p.add_argument(
        "--task-filename",
        default="gemma-4-e2b-it.task",
        help="Final .task path (absolute or under --output-dir).",
    )
    p.add_argument(
        "--prefill-lengths",
        default="256",
        help=(
            "Comma-separated prefill signature lengths (e.g. 256 or 256,2048). "
            "Each extra length increases converter RAM/time; use 256 alone if the process is killed."
        ),
    )
    p.add_argument("--cache-length", type=int, default=4096)
    p.add_argument(
        "--quantization-recipe",
        default="dynamic_wi8_afp32",
        help="LiteRT quant recipe name, or empty for none.",
    )
    p.add_argument(
        "--export-vision-encoder",
        action=argparse.BooleanOptionalAction,
        default=False,
        help="Export vision encoder/adapter tflites (full multimodal). Default false for text-only app bundles; forces external embedder.",
    )
    p.add_argument("--trust-remote-code", action="store_true")
    p.add_argument(
        "--no-jinja-template",
        dest="use_jinja_template",
        action="store_false",
        default=True,
        help="Disable jinja chat template in LiteRT LM metadata (not used when bundle_litert_lm=false).",
    )
    p.add_argument(
        "--experimental-lightweight-conversion",
        action="store_true",
        help="Pass through to LiteRT export (may lower peak memory; check litert-torch release notes).",
    )
    p.add_argument(
        "--export-per-layer-embedder",
        action=argparse.BooleanOptionalAction,
        default=True,
        help=(
            "Export Gemma 4 per-layer embedder if required by the checkpoint. "
            "This step can be very memory-heavy; turning it off may produce an incomplete bundle."
        ),
    )
    args = p.parse_args()
    if not args.hf_model or not os.path.isdir(args.hf_model):
        p.error(f"--hf-model must be an existing directory (got {args.hf_model!r})")

    output_dir = os.path.abspath(args.output_dir)
    os.makedirs(output_dir, exist_ok=True)

    free_gib = shutil.disk_usage(output_dir).free / (1024**3)
    if free_gib < 45:
        print(
            f"WARNING: Only about {free_gib:.1f} GiB free on the volume containing "
            f"{output_dir!r}. Gemma 4 E2B-style export can fill tens of gigabytes; "
            "use another --output-dir or free space to avoid 'No space left on device'.",
            file=sys.stderr,
        )

    prefill_lengths = [int(x.strip()) for x in args.prefill_lengths.split(",") if x.strip()]
    q = args.quantization_recipe.strip() or None

    import transformers

    tok = transformers.AutoTokenizer.from_pretrained(args.hf_model, trust_remote_code=args.trust_remote_code)
    start = tok.bos_token or ""
    stops = _stop_tokens_for_bundler(tok)

    print("Step 1/2: LiteRT Torch export (long-running, high RAM for multi-billion checkpoints)...")
    # Stage 1: export the large prefill/decode model (+ external embedder + tokenizer).
    # Exporting additional models (e.g., per-layer embedder) in the same process can
    # hit very high peak RSS on macOS, leading to `zsh: killed`. We'll run that stage
    # in a separate Python process when enabled.
    exported, _cfg = _run_litert_export(
        hf_model=os.path.abspath(args.hf_model),
        output_dir=output_dir,
        prefill_lengths=prefill_lengths,
        cache_length=args.cache_length,
        quantization_recipe=q,
        export_vision_encoder=args.export_vision_encoder,
        trust_remote_code=args.trust_remote_code,
        use_jinja_template=args.use_jinja_template,
        experimental_lightweight_conversion=args.experimental_lightweight_conversion,
        export_additional_models=False,
    )

    if not exported.prefill_decode_model_path or not os.path.isfile(exported.prefill_decode_model_path):
        raise SystemExit("Export did not produce prefill_decode_model_path")

    spm_path = _ensure_sentencepiece_for_bundler(
        exported.tokenizer_model_path,
        args.hf_model,
        output_dir,
    )

    per_layer_path = os.path.join(output_dir, "per_layer_embedder_quantized.tflite")
    if args.export_per_layer_embedder and not os.path.isfile(per_layer_path):
        print("Extra stage: exporting per-layer embedder in a fresh process...")
        helper = Path(__file__).resolve().parent / "_litert_export_additional_models.py"
        subprocess.check_call(
            [
                sys.executable,
                str(helper),
                "--hf-model",
                os.path.abspath(args.hf_model),
                "--output-dir",
                output_dir,
                "--quantization-recipe",
                (q or ""),
                "--trust-remote-code" if args.trust_remote_code else "--no-trust-remote-code",
                "--experimental-lightweight-conversion" if args.experimental_lightweight_conversion else "--no-experimental-lightweight-conversion",
            ]
        )

    task_path = args.task_filename
    if not os.path.isabs(task_path):
        task_path = os.path.join(output_dir, task_path)

    manifest = {
        "tflite_model": exported.prefill_decode_model_path,
        "tokenizer_model": spm_path,
        "start_token": start,
        "stop_tokens": stops,
        "output_filename": task_path,
    }
    if exported.embedder_model_path:
        manifest["tflite_embedder"] = exported.embedder_model_path
    if exported.additional_model_paths:
        ple = exported.additional_model_paths.get("per_layer_embedder")
        if ple:
            manifest["tflite_per_layer_embedder"] = ple
    elif os.path.isfile(per_layer_path):
        manifest["tflite_per_layer_embedder"] = per_layer_path
    if exported.vision_encoder_model_path:
        manifest["tflite_vision_encoder"] = exported.vision_encoder_model_path
    if exported.vision_adapter_model_path:
        manifest["tflite_vision_adapter"] = exported.vision_adapter_model_path

    manifest_path = os.path.join(output_dir, "mediapipe_bundle_manifest.json")
    with open(manifest_path, "w", encoding="utf-8") as f:
        json.dump(manifest, f, indent=2)
    print("Wrote manifest:", manifest_path)

    # Prompt wrapping: app sends full Gemma 4 turn strings; leave bundler prompt fields unset.
    print("Step 2/2: MediaPipe bundler (subprocess, mediapipe-only)...")
    helper = Path(__file__).resolve().parent / "_mediapipe_bundle_from_manifest.py"
    subprocess.check_call([sys.executable, str(helper), manifest_path])
    print("Done. Task bundle:", task_path)


if __name__ == "__main__":
    main()
