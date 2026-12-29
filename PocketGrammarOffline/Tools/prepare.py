#!/usr/bin/env python3
"""Stage Swift sources and the pinned Gemma model, or check them offline."""

import argparse
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import re
import shutil
import subprocess
import sys
import tarfile
import tempfile

ROOT = Path(__file__).resolve().parents[1]
CACHE = ROOT / ".cache"
VENDOR = ROOT / "Vendor"
MODEL = ROOT / "Models/Gemma"
SPEC = json.loads((ROOT / "Tools/gemma.json").read_text())
SEEDS = json.loads((ROOT / "Tools/seeds.json").read_text())
PINS = {
    "swift-numerics": "1.0.2",
    "swift-syntax": "602.0.0",
    "swift-collections": "1.2.1",
    "swift-crypto": "3.12.3",
    "swift-asn1": "1.3.1",
    "swift-jinja": "2.0.0",
    "swift-huggingface": "0.8.1",
    "yyjson": "0.12.0",
}
SUBMODULES = {
    "mlx": "ce45c52505c8158ea48d2a54e8caae05efd86bfe",
    "mlx-c": "0726ca922fc902c4c61ef9c27d94132be418e945",
}
WEIGHTS = "model.safetensors"


def require(condition, message):
    if not condition:
        raise ValueError(message)


def sha256(path):
    digest = hashlib.sha256()
    with path.open("rb") as f:
        for block in iter(lambda: f.read(2 * 1024 * 1024), b""):
            digest.update(block)
    return digest.hexdigest()


def download(url, target, resume=False):
    """Leave partial transfers outside the app. Never change global Git settings."""
    if target.is_file():
        return target
    target.parent.mkdir(parents=True, exist_ok=True)
    partial = target.with_name(target.name + ".part")
    args = ["curl", "-q", "--fail", "--location", "--proto", "=https",
            "--http1.1", "--retry", "3", "--connect-timeout", "15",
            "--speed-limit", "100", "--speed-time", "120", "--show-error",
            "--progress-bar" if sys.stderr.isatty() else "--silent",
            "--output", str(partial)]
    print("Fetching", url, flush=True)
    if resume and partial.exists():
        result = subprocess.run(args + ["--continue-at", "-", url])
        if result.returncode == 33:  # The server does not support range requests.
            subprocess.run(args + [url], check=True)
        else:
            result.check_returncode()
    else:
        subprocess.run(args + [url], check=True)
    partial.replace(target)
    return target


def extract(source, target):
    """Strip the GitHub archive wrapper. Materialize links last, inside this package."""
    target.mkdir(parents=True, exist_ok=True)
    require(not any(target.iterdir()), "Refusing to replace " + str(target))
    links = []
    with tarfile.open(source, "r:gz") as archive:
        for entry in archive:
            parts = PurePosixPath(entry.name).parts
            require(parts and ".." not in parts and parts[0] != "/", "Unsafe archive path")
            if len(parts) < 2 or any(p.lower() in {".git", ".gitattributes", ".gitignore",
                    ".gitmodules", ".swiftpm", ".build", ".ds_store"} for p in parts):
                continue
            path = target.joinpath(*parts[1:])
            if entry.isdir():
                path.mkdir(parents=True, exist_ok=True)
            elif entry.isfile():
                path.parent.mkdir(parents=True, exist_ok=True)
                with archive.extractfile(entry) as src, path.open("xb") as dst:
                    shutil.copyfileobj(src, dst)
                path.chmod(0o755 if entry.mode & 0o111 else 0o644)
            elif entry.issym():
                links.append((path, entry.linkname))
            else:
                raise ValueError("Unsupported archive entry " + entry.name)
    for path, link in links:
        require(not os.path.isabs(link) and (path.parent / link).resolve().is_relative_to(
            target.resolve()), "Unexpected external link in " + str(source))
        path.parent.mkdir(parents=True, exist_ok=True)
        path.symlink_to(link)
    for path, _ in links:
        require(path.resolve().is_relative_to(target.resolve()), "Link leaves package")


def archive_for(name, entry):
    base = ROOT / "Seed" / (name + ".tar.gz")
    if name in SEEDS and base.exists():
        require(sha256(base) == SEEDS[name]["sha256"], "Damaged archive " + str(base))
        return base
    repo, ref = entry["repo"], entry["ref"]
    return download(f"https://codeload.github.com/{repo}/tar.gz/{ref}",
                    CACHE / "archives" / f"{name}-{ref}.tar.gz")


def manifest(folder):
    # This evaluates only the manifest. It does not resolve or clone dependencies.
    command = ["swift", "package", "--package-path", str(folder), "--scratch-path",
               str(CACHE / "swift" / folder.name), "dump-package"]
    result = subprocess.run(command, check=True, stdout=subprocess.PIPE)
    data = json.loads(result.stdout)
    for target in data["targets"]:
        require(not target.get("url"), f"{folder.name} has a remote binary target")
    return data["dependencies"]


def version(value):
    require(re.fullmatch(r"[0-9]+\.[0-9]+\.[0-9]+", value),
            f"Review unsupported version {value}")
    return tuple(map(int, value.split(".")))


def register(edge, packages):
    require("sourceControl" in edge, "Review unexpected dependency " + str(edge))
    dep = edge["sourceControl"][0]
    url = dep["location"]["remote"][0]["urlString"].removesuffix(".git")
    match = re.fullmatch(r"https://github\.com/([\w-][\w.-]*/[\w-][\w.-]*)", url)
    require(match, "Review unsupported package URL " + url)
    repo, key = match[1], dep["identity"]
    require(key == repo.split("/")[1].lower() and key not in (".", ".."),
            "Review unexpected package identity " + key)
    requirement = dep["requirement"]
    if "exact" in requirement:
        low = requirement["exact"][0]
        high = None
    else:
        require("range" in requirement, f"Pin {key} to a stable release")
        bounds = requirement["range"][0]
        low, high = bounds["lowerBound"], bounds["upperBound"]
    entry = packages.setdefault(key, {"repo": repo})
    require(entry["repo"].lower() == repo.lower(), f"Conflicting repositories for {key}")
    limits = entry.setdefault("bounds", [])
    limits.append([low, high])

    def fits(candidate):
        return all((version(lo) <= version(candidate) < version(hi)) if hi else candidate == lo
                   for lo, hi in limits)

    chosen = entry.get("version", PINS.get(key, low))
    if not fits(chosen) and key not in SEEDS and "dependencies" not in entry:
        chosen = max((lo for lo, _ in limits), key=version)
    require(fits(chosen), f"{key} {chosen} conflicts with {limits}. Review PINS in Tools/prepare.py")
    if key not in SEEDS:
        entry.update(version=chosen, ref=chosen)
    return key


def localize(folder, packages):
    # Use the supplied non-Xet manifests. The app reads only local files.
    if folder.name in ("swift-transformers", "swift-huggingface"):
        for alternate in folder.glob("Package@swift-*.swift"):
            alternate.unlink()
    deps = [register(edge, packages) for edge in manifest(folder)]
    if deps:
        paths = ", ".join(f'.package(path: "../{name}")' for name in deps)
        patch = ("\n// PocketGrammar uses local sources for this package graph.\n"
                 f"package.dependencies = [{paths}]\n")
        for file in [folder / "Package.swift", *folder.glob("Package@swift-*.swift")]:
            with file.open("a", encoding="utf-8") as f:
                f.write(patch)
    return deps


def tree_digest(folder):
    result = hashlib.sha256()
    for path in sorted(folder.rglob("*")):
        rel = path.relative_to(folder)
        if any(p in {".DS_Store", ".swiftpm", ".build", "xcuserdata"} for p in rel.parts):
            continue
        if path.is_symlink():
            value = "link:" + os.readlink(path)
        elif path.is_file():
            value = sha256(path)
        else:
            continue
        result.update((rel.as_posix() + "\0" + value + "\n").encode())
    return result.hexdigest()


def check_packages(root):
    lock = root / "sources.json"
    require(lock.is_file(), "Missing Vendor/sources.json. Run setup with --fetch first.")
    packages = json.loads(lock.read_text())
    for name, seed in SEEDS.items():
        require(packages.get(name, {}).get("ref") == seed["ref"], "Wrong version of " + name)
    for name, entry in packages.items():
        require(re.fullmatch(r"[\w.-]+", name) and name not in (".", ".."), "Invalid package name")
        folder = root / name
        require((folder / "Package.swift").is_file(), "Missing package " + name)
        require(tree_digest(folder) == entry["tree"], f"Missing or changed source files in {name}")
        actual = []
        for edge in manifest(folder):
            require("fileSystem" in edge, f"Unresolved dependency in {name}")
            local = edge["fileSystem"][0]
            path = Path(local["path"]).resolve()
            require(path.parent == root.resolve() and path.name in packages,
                    f"Unexpected local dependency in {name}")
            actual.append(path.name)
        require(sorted(actual) == sorted(entry["dependencies"]), f"Unexpected dependencies in {name}")
    for name, ref in SUBMODULES.items():
        directory = root / "mlx-swift/Source/Cmlx" / name
        require((directory / "mlx").is_dir() and
                packages["mlx-swift"]["submodules"][name]["ref"] == ref,
                "Incomplete MLX source " + name)
    print(f"Verified {len(packages)} local Swift packages and both MLX source trees.")


def prepare_packages():
    if VENDOR.exists():
        return check_packages(VENDOR)
    packages = {key: dict(value) for key, value in SEEDS.items()}
    CACHE.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(dir=CACHE) as temp:
        stage = Path(temp) / "Vendor"
        while True:
            name = next((n for n, entry in packages.items() if "dependencies" not in entry), None)
            if name is None:
                break
            entry = packages[name]
            source = archive_for(name, entry)
            folder = stage / name
            print(f"Preparing {name} {entry['version']}", flush=True)
            extract(source, folder)
            entry["archiveSHA256"] = sha256(source)
            entry["dependencies"] = localize(folder, packages)
        modules = packages["mlx-swift"]["submodules"] = {}
        for name, ref in SUBMODULES.items():
            modules[name] = {"repo": "ml-explore/" + name, "ref": ref}
            source = archive_for(name, modules[name])
            extract(source, stage / "mlx-swift/Source/Cmlx" / name)
            modules[name]["archiveSHA256"] = sha256(source)
        for name, entry in packages.items():
            entry["tree"] = tree_digest(stage / name)
        (stage / "sources.json").write_text(json.dumps(packages, indent=2, sort_keys=True) + "\n")
        check_packages(stage)
        stage.rename(VENDOR)


def check_model_file(path):
    require(path.is_file(), "Missing " + str(path))
    if path.name == WEIGHTS:
        require(path.stat().st_size > 1_000_000,
                "Gemma weights are incomplete. For a Git LFS checkout run git lfs pull.")
        require(sha256(path) == SPEC["sha256"], "Wrong Gemma weights in " + str(path))
    else:
        require(isinstance(json.loads(path.read_bytes()), dict), "Invalid model JSON in " + str(path))


def check_model():
    require((MODEL / "Notice").is_file(), "Missing Models/Gemma/Notice")
    for name in SPEC["files"]:
        check_model_file(MODEL / name)
    print("Verified the seven Gemma files including the full weights SHA-256.")


def prepare_model(model_dir):
    base = SPEC["repository"] + "/resolve/" + SPEC["revision"]
    pending = []
    for name in SPEC["files"]:
        dest = MODEL / name
        if dest.exists():
            check_model_file(dest)
            continue
        if model_dir:
            source = model_dir / name
        else:
            source = download(base + "/" + name, CACHE / "model" / SPEC["revision"] / name,
                              resume=(name == WEIGHTS))
        try:
            check_model_file(source)
        except ValueError:
            if not model_dir:
                source.unlink(missing_ok=True)
            raise
        pending.append((source, dest))
    CACHE.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(dir=CACHE) as temp:
        for source, dest in pending:
            staged = Path(temp) / dest.name
            if model_dir:
                shutil.copyfile(source, staged)
            else:
                source.replace(staged)
            staged.replace(dest)
    check_model()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    action = parser.add_mutually_exclusive_group()
    action.add_argument("--fetch", action="store_true", help="prepare missing materials once")
    action.add_argument("--check", action="store_true", help="check locally without downloading (default)")
    parser.add_argument("--only", choices=["packages", "model"], help="limit to one step")
    parser.add_argument("--model-dir", type=Path, help="import the seven files from an existing snapshot")
    args = parser.parse_args()
    if args.model_dir and (not args.fetch or args.only == "packages"):
        parser.error("Use --model-dir with --fetch and include the model step")
    success = True
    actions = {"packages": prepare_packages if args.fetch else lambda: check_packages(VENDOR),
               "model": (lambda: prepare_model(args.model_dir)) if args.fetch else check_model}
    for part, run in actions.items():
        if args.only and args.only != part:
            continue
        try:
            run()
        except (OSError, subprocess.CalledProcessError, KeyError, ValueError, tarfile.TarError) as error:
            if isinstance(error, subprocess.CalledProcessError):
                tool = error.cmd[0]
                hint = ("Check the connection or proxy, then rerun --fetch." if tool == "curl"
                        else "Review the Swift manifest error above and the active Xcode version.")
                print(f"{part} incomplete. {tool} exited with {error.returncode}. {hint}", file=sys.stderr)
            else:
                print(f"{part} incomplete: {error}", file=sys.stderr)
            success = False
    if success and not args.only:
        print("Local inputs verified. Open PocketGrammar.xcodeproj in Xcode.")
    return 0 if success else 1


if __name__ == "__main__":
    sys.exit(main())
