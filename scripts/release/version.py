#!/usr/bin/env python3
"""Compute a pre-release build version from the last release base and build id."""
from __future__ import annotations
import argparse, re

def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument('--base', required=True)
    ap.add_argument('--build-id', required=True)
    ap.add_argument('--kind', choices=['display', 'deb', 'nsis'], default='display')
    a = ap.parse_args()
    base = a.base.strip()
    raw = re.sub(r'[^A-Za-z0-9.]+', '.', a.build_id.strip()).strip('.')
    if not raw:
        raise SystemExit('empty build id')
    if a.kind == 'display':
        print(f'{base}+build.{raw}')
    elif a.kind == 'deb':
        print(f'{base}+{raw}')
    else:
        match = re.search(r'\d+', raw)
        numeric = match.group(0) if match else '0'
        print(f'{base}.{numeric}')
    return 0

if __name__ == '__main__':
    raise SystemExit(main())
