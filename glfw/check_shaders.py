#!/usr/bin/env python3
"""Validate the checked-in GLFW GLSL shaders with glslangValidator."""
from __future__ import annotations

import argparse
import shutil
import subprocess
import sys
from pathlib import Path


ROOT = Path(__file__).resolve().parent
SHADERS: tuple[tuple[str, Path], ...] = (
    ("vert", ROOT / "3_glfw_instanced.vs"),
    ("frag", ROOT / "3_glfw_instanced.fs"),
    ("vert", ROOT / "diag_viewer" / "diag_viewer.vs"),
    *[("frag", shader) for shader in sorted((ROOT / "diag_viewer").glob("*.frag"))],
)


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Validate fasm2 GLFW example shaders with glslangValidator."
    )
    parser.add_argument(
        "--validator",
        default=shutil.which("glslangValidator") or "glslangValidator",
        help="path to glslangValidator (default: search PATH)",
    )
    return parser.parse_args()


def main() -> int:
    args = parse_args()
    validator = shutil.which(args.validator) or args.validator
    if not shutil.which(validator) and not Path(validator).is_file():
        print(
            "error: glslangValidator was not found; install Khronos glslang tools "
            "or pass --validator PATH",
            file=sys.stderr,
        )
        return 127

    for stage, shader in SHADERS:
        rel = shader.relative_to(ROOT)
        print(f"validate {stage:4s} {rel}")
        subprocess.run([validator, "-S", stage, str(shader)], check=True)

    print(f"validated {len(SHADERS)} shader files")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
