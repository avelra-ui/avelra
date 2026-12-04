#!/usr/bin/env python3
"""Compute a pre-release build version from the last release base and build id."""
from __future__ import annotations
import argparse, os, re

def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument('--base', required=True)
    ap.add_argument('--build-id', required=True)
    ap.add_argument('--kind', choices=['display', 'deb', 'nsis', 'json'], default='display')
    ap.add_argument('--channel', default='pre-release')
    a = ap.parse_args()
    base = a.base.strip()
    raw = re.sub(r'[^A-Za-z0-9.]+', '.', a.build_id.strip()).strip('.')
    if not raw:
        raise SystemExit('empty build id')
    if a.kind == 'display':
        print(f'{base}+build.{raw}')
    elif a.kind == 'deb':
        print(f'{base}+{raw}')
    elif a.kind == 'nsis':
        match = re.search(r'\d+', raw)
        numeric = match.group(0) if match else '0'
        print(f'{base}.{numeric}')
    else:
        import json
        print(json.dumps({
            'version': f'{base}+build.{raw}',
            'base_version': base,
            'build_id': a.build_id,
            'commit': os.environ.get('GITHUB_SHA', ''),
            'channel': a.channel,
        }, separators=(',', ':')))
    return 0

if __name__ == '__main__':
    raise SystemExit(main())
