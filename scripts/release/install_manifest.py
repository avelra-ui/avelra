#!/usr/bin/env python3
"""Generate an install manifest for one release artifact."""
from __future__ import annotations
import argparse, getpass, hashlib, json, os, stat
from pathlib import Path

SCHEMA = 1


def sha256(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()


def entry(path: Path, root: Path) -> dict:
    rel = path.relative_to(root).as_posix()
    if rel == ".":
        rel = ""
    st = path.lstat()
    if stat.S_ISLNK(st.st_mode):
        return {"path": rel, "type": "symlink", "mode": None,
                "target": os.readlink(path)}
    if path.is_dir():
        return {"path": rel, "type": "dir", "mode": format(stat.S_IMODE(st.st_mode), "04o"),
                }
    return {"path": rel, "type": "file", "mode": format(stat.S_IMODE(st.st_mode), "04o"),
            "sha256": sha256(path), "size": st.st_size}


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--source", required=True, choices=["tar", "deb", "zip", "nsis", "dmg"])
    ap.add_argument("--artifact", required=True, type=Path)
    ap.add_argument("--root", required=True, type=Path)
    ap.add_argument("--version", required=True)
    ap.add_argument("--target", required=True)
    ap.add_argument("--commit", required=True)
    ap.add_argument("--build-id", default="")
    ap.add_argument("--base-version", default="")
    ap.add_argument("--channel", default="release")
    ap.add_argument("--install-root-kind", required=True, choices=["prefix", "absolute", "env"])
    ap.add_argument("--install-root-value", default=None)
    ap.add_argument("--install-root-subdir", default=None)
    ap.add_argument("--package-manager", required=True)
    ap.add_argument("--package-name", default="avelra")
    ap.add_argument("--package-version", default=None)
    ap.add_argument("--package-arch", default=None)
    ap.add_argument("--package-metadata", default="{}")
    ap.add_argument("--output", required=True, type=Path)
    args = ap.parse_args()
    if not args.artifact.is_file():
        raise SystemExit(f"artifact not found: {args.artifact}")
    if not args.root.is_dir():
        raise SystemExit(f"root not found: {args.root}")
    entries = [entry(p, args.root) for p in sorted(args.root.rglob("*"))]
    entries = [e for e in entries if e["path"]]
    manifest = {
        "schema_version": SCHEMA,
        "source": args.source,
        "release": {"version": args.version, "target": args.target, "commit": args.commit},
        "identity": {"version": args.version, "base_version": args.base_version or args.version,
                     "build_id": args.build_id, "commit": args.commit,
                     "channel": args.channel},
        "artifact": {"name": args.artifact.name, "sha256": sha256(args.artifact),
                     "size": args.artifact.stat().st_size},
        "install_root": {"kind": args.install_root_kind, "value": args.install_root_value,
                         "subdir": args.install_root_subdir},
        "entries": entries,
        "package": {"manager": args.package_manager, "name": args.package_name,
                    "version": args.package_version or args.version,
                    "architecture": args.package_arch or args.target,
                    "metadata": json.loads(args.package_metadata)},
    }
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(manifest, indent=2) + "\n")
    print(f"install manifest: {args.output} entries={len(entries)} source={args.source}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
