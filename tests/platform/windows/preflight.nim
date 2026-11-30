## Windows preflight logic tests.

import std/[strutils, unittest]

import cli/platform_checks

suite "Windows preflight":
  test "supported Windows snapshot":
    let checks = evaluateWindows(PlatformSnapshot(
      osVersion: "10.0.19044",
      arch: "AMD64",
      webView2Version: "120.0.2210.91",
      vcRuntime: true
    ))
    check failures(checks) == 0

  test "missing Windows dependencies":
    let checks = evaluateWindows(PlatformSnapshot(
      osVersion: "6.1.7601",
      arch: "AMD64"
    ))
    check failures(checks) == 2
    check checks[0].warning
    check checks[1].state == checkMissing
    check checks[2].state == checkMissing

  test "old Windows with dependencies is a warning":
    let checks = evaluateWindows(PlatformSnapshot(
      osVersion: "10.0.19043",
      arch: "AMD64",
      webView2Version: "120.0.0",
      vcRuntime: true
    ))
    check failures(checks) == 0
    check checks[0].state == checkTooOld
    check checks[0].warning

  test "WebView2 too old":
    let checks = evaluateWindows(PlatformSnapshot(
      osVersion: "10.0.19045",
      arch: "AMD64",
      webView2Version: "99.0.0",
      vcRuntime: true
    ))
    check failures(checks) == 1
    check checks[1].state == checkTooOld
    check checks[1].detail.contains("99.0.0")

  test "Windows version boundary":
    check evaluateWindows(PlatformSnapshot(
      osVersion: "10.0.19043",
      arch: "AMD64",
      webView2Version: "120.0.0",
      vcRuntime: true
    ))[0].state == checkTooOld
    check evaluateWindows(PlatformSnapshot(
      osVersion: "10.0.19044",
      arch: "AMD64",
      webView2Version: "120.0.0",
      vcRuntime: true
    ))[0].state == checkOk
