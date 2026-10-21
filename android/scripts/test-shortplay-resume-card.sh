#!/usr/bin/env bash
# 不需要模拟器、Gradle 或真实用户数据，执行原生桥的纯逻辑回归。
set -euo pipefail
android_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
test_output="$(mktemp -d "${TMPDIR:-/tmp}/danbo-resume-tests.XXXXXX")"
trap 'rm -rf "$test_output"' EXIT
jdk_bin="${JAVA_HOME:+${JAVA_HOME}/bin/}"
"${jdk_bin}javac" -d "$test_output" \
  "$android_root/app/src/main/java/com/danbo/danbo/ShortplayResumeCardState.java" \
  "$android_root/app/src/test/java/com/danbo/danbo/ShortplayResumeCardStateTest.java"
"${jdk_bin}java" -cp "$test_output" com.danbo.danbo.ShortplayResumeCardStateTest
