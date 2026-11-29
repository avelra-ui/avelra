## Shared platform version comparison tests.

import std/unittest

import cli/platform_checks

suite "platform checks":
  test "compares versions numerically":
    check versionCmp("10.0.17763", "10.0.19045") < 0
    check versionCmp("10.0.19044", "10.0.19044") == 0
    check versionCmp("10.0.19043", "10.0.19044") < 0
    check versionCmp("12.0", "11.7") > 0
    check versionCmp("120.0.1", "120.0.1") == 0
