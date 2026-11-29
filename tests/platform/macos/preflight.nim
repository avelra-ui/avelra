## macOS preflight logic tests.

import std/unittest

import cli/platform_checks

suite "macOS preflight":
  test "supported macOS snapshot":
    let checks = evaluateMacos(PlatformSnapshot(
      osVersion: "14.5",
      arch: "x86_64",
      webKitPresent: true
    ))
    check failures(checks) == 0

  test "unsupported macOS snapshot":
    let checks = evaluateMacos(PlatformSnapshot(
      osVersion: "11.7",
      arch: "arm64",
      webKitPresent: false
    ))
    check failures(checks) == 3
