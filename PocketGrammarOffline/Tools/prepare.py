#!/usr/bin/env python3
"""Read-only verification of the offline distribution. No network or Xcode required."""

import argparse
import hashlib
import json
import os
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[1]
VENDOR = ROOT / "Vendor"
MODEL = ROOT / "Models" / "Gemma"
PARTS = ROOT / "Models" / "Weights"


def require(condition, detail):
    if not condition:
        raise ValueError(detail)


def digest(paths):
    result = hashlib.sha256()
    for path in paths:
        with path.open("rb") as stream:
            for block in iter(lambda: stream.read(2 * 1024 * 1024), b""):
                result.update(block)
    return result.hexdigest()


def tree_digest(folder):
    result = hashlib.sha256()
    for path in sorted(folder.rglob("*")):
        rel = path.relative_to(folder)
        if any(p in {".DS_Store", ".swiftpm", ".build", "xcuserdata"} for p in rel.parts):
            continue
        if path.is_symlink():
            value = "link:" + os.readlink(path)
        elif path.is_file():
            value = digest([path])
        else:
            continue
        result.update((rel.as_posix() + "\0" + value + "\n").encode())
    return result.hexdigest()


def check_packages():
    packages = json.loads((VENDOR / "sources.json").read_text())
    seeds = json.loads((ROOT / "Tools" / "seeds.json").read_text())
    require(len(packages) == 12, "Incomplete local package list")
    for name, record in seeds.items():
        require(packages[name]["ref"] == record["ref"], f"Unexpected revision of {name}")
    for name, record in packages.items():
        require(Path(name).name == name and name not in ("", ".", ".."), "Invalid package name")
        folder = VENDOR / name
        require((folder / "Package.swift").is_file(), f"Missing package {name}")
        require(set(record["dependencies"]) <= packages.keys(), f"Missing dependency of {name}")
        require(tree_digest(folder) == record["tree"], f"Modified or missing files in {name}")
    shaders = ROOT / "Seed" / "Metal" / "mlx.metallib"
    require(digest([shaders]) == "5e130d9196610be6ffa3cfdb2d9adabc6a93233313e4270faf3bcff9f33ad542",
            "Missing or damaged Metal library")
    print("Verified all 12 local packages, MLX sources and the iPhone Metal library.")


def check_model():
    spec = json.loads((ROOT / "Tools" / "gemma.json").read_text())
    checks = dict(line.split("  ", 1)[::-1] for line in
                  (MODEL / "Checksums.sha256").read_text().splitlines() if line)
    require(set(checks) == set(spec["files"]) and checks["model.safetensors"] == spec["sha256"],
            "Model checksum list does not match the pinned version")
    inputs = (ROOT / "Tools" / "GemmaInputs.xcfilelist").read_text().splitlines()
    expected = set()
    for line in inputs:
        require(line.startswith("$(SRCROOT)/Models/"), f"Invalid model input {line}")
        path = ROOT / line[len("$(SRCROOT)/"):]
        require(path.is_file() and path.stat().st_size > 0, f"Missing {path}")
        expected.add(path)
    for name in ("Notice", "License.md", "Terms.md", "Prohibited-Use.md",
                 "ThirdPartyNotices.txt", "Checksums.sha256"):
        require(MODEL / name in expected, f"Missing build input {name}")
    for name, checksum in checks.items():
        if name == "model.safetensors":
            files = [PARTS / f"model.{i:03d}" for i in range(123)]
        elif name == "tokenizer.json":
            files = [PARTS / f"tokenizer.{i:03d}" for i in range(6)]
        else:
            files = [MODEL / name]
        require(set(files) <= expected, f"Missing Xcode inputs for {name}")
        require(digest(files) == checksum, f"Missing or damaged contents for {name}")
    print("All seven Gemma files match the original snapshot.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="run the default verification")
    parser.add_argument("--only", choices=("model", "packages"))
    args = parser.parse_args()
    try:
        if args.only != "model":
            check_packages()
        if args.only != "packages":
            check_model()
    except (OSError, ValueError, KeyError) as error:
        print(f"Verification failed: {error}", file=sys.stderr)
        return 1
    print("Local inputs verified.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
