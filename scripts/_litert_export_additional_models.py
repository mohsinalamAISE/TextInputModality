#!/usr/bin/env python3
"""
LiteRT-only helper to export Gemma 4 "additional models" (currently per-layer embedder).

This is intended to be run as a separate process to reduce peak memory compared to
exporting everything in one run.
"""

from __future__ import annotations

import argparse
import dataclasses
import os
import warnings


def _export_additional_models(
    hf_model: str,
    output_dir: str,
    quantization_recipe: str | None,
    trust_remote_code: bool,
    experimental_lightweight_conversion: bool,
) -> None:
    from litert_torch.generative.export_hf.core import export_lib
    from litert_torch.generative.export_hf.core import exportable_module
    from litert_torch.generative.export_hf.core import exportable_module_config

    ExportTask = exportable_module_config.ExportTask

    export_config = exportable_module.ExportableModuleConfig(
        model=hf_model,
        output_dir=output_dir,
        work_dir=output_dir,
        task=ExportTask.IMAGE_TEXT_TO_TEXT,
        keep_temporary_files=True,
        trust_remote_code=trust_remote_code,
        quantization_recipe=quantization_recipe,
        bundle_litert_lm=False,
        export_vision_encoder=False,
        experimental_lightweight_conversion=experimental_lightweight_conversion,
        # Matches the main script's text-only path.
        externalize_embedder=True,
        single_token_embedder=True,
    )

    source = export_lib.load_model(
        hf_model,
        trust_remote_code=trust_remote_code,
        auto_model_override=None,
        task=ExportTask.IMAGE_TEXT_TO_TEXT,
    )
    export_config = export_lib.update_export_config(export_config, source)
    exported = export_lib.ExportedModelArtifacts()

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
        export_lib.export_additional_models(source, export_config, exported)


def main() -> None:
    p = argparse.ArgumentParser()
    p.add_argument("--hf-model", required=True)
    p.add_argument("--output-dir", required=True)
    p.add_argument("--quantization-recipe", default="dynamic_wi8_afp32")
    p.add_argument("--trust-remote-code", action=argparse.BooleanOptionalAction, default=False)
    p.add_argument(
        "--experimental-lightweight-conversion",
        action=argparse.BooleanOptionalAction,
        default=False,
    )
    args = p.parse_args()

    hf_model = os.path.abspath(args.hf_model)
    output_dir = os.path.abspath(args.output_dir)
    os.makedirs(output_dir, exist_ok=True)

    q = args.quantization_recipe.strip() or None
    _export_additional_models(
        hf_model=hf_model,
        output_dir=output_dir,
        quantization_recipe=q,
        trust_remote_code=args.trust_remote_code,
        experimental_lightweight_conversion=args.experimental_lightweight_conversion,
    )


if __name__ == "__main__":
    main()

