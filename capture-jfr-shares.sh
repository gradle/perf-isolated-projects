#!/usr/bin/env bash
# CPU-sample shares of a whole cold build, repeated for stability — backs the "3.2% of CPU
# samples touch xdcl.*" figure with n captures instead of one.
#
# Each capture is one `gradle-profiler --profile async-profiler-all` run of xdcl_blchange_vt,
# the same scenario the original deck capture used (cold daemon, vintage, ABI change to the
# reaction — for XDCL a build-logic change costs the same as any cold build). gradle-profiler
# downloads async-profiler on first use if it is not already present.
#
# The share computation is pinned below and reproduces the original capture's numbers on its
# own stacks file (profile-out-xdcl-jfr-vt: xdcl 3.20%, dependency resolution 12.09%, of
# which 10.07 points inside execution-plan calculation; plan-own 8.47%):
#
#   total            all samples in <scenario>-*-cpu-raw-stacks.txt. async-profiler's cpu
#                    event samples on-CPU threads only, so idle daemon threads are already
#                    excluded — no share is computed against wall-clock-idle stacks.
#   xdcl / parse     samples whose stack contains any "xdcl." frame; the parse sub-bucket is
#                    frames in "xdcl.text." or "xdcl.data." (lexing, parsing, AST), the rest
#                    is evaluation and the Gradle integration.
#   dep_resolution   stacks touching org.gradle.api.internal.artifacts, or the component /
#                    resolve engine (org.gradle.internal.component, org.gradle.internal.resolve).
#   plan_total       stacks touching org.gradle.execution.plan.
#   dep_inside_plan  samples counted in both of the previous two buckets — resolution
#                    triggered from inside execution-plan calculation.
#   plan_own         plan_total minus dep_inside_plan.
#
# Attribution is stack-touch ("samples that touch X"), never a bare leaf-package count.
#
# Usage:
#   DISTRO='...' ./capture-jfr-shares.sh [runs]              # default 3, ~2-3 min per run
#   ./capture-jfr-shares.sh --compute <cpu-raw-stacks.txt>   # just the share computation
#
# Output: profile-out-deck-jfr/run-<i>/ (flamegraphs, stacks, .jfr) and
#         profile-out-deck-jfr/shares.csv

set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
OUT="$ROOT/profile-out-deck-jfr"
CSV="$OUT/shares.csv"

csv_header() {
  echo "run,total_samples,xdcl_pct,xdcl_parse_pct,xdcl_rest_pct,dep_resolution_pct,plan_total_pct,dep_inside_plan_pct,plan_own_pct"
}

compute_shares() { # <label> <stacks-file> -> one CSV row on stdout
  local label="$1" stacks="$2"
  awk -v label="$label" '
    {
      n = $NF; total += n
      if (index($0, "xdcl.")) {
        x += n
        if (index($0, "xdcl.text.") || index($0, "xdcl.data.")) xp += n
      }
      a = index($0, "org.gradle.api.internal.artifacts") \
        || index($0, "org.gradle.internal.component") \
        || index($0, "org.gradle.internal.resolve")
      p = index($0, "org.gradle.execution.plan")
      if (a) A += n
      if (p) P += n
      if (a && p) B += n
    }
    END {
      if (!total) { print "error: no samples in stacks file" > "/dev/stderr"; exit 1 }
      printf "%s,%d,%.2f,%.2f,%.2f,%.2f,%.2f,%.2f,%.2f\n",
        label, total, 100*x/total, 100*xp/total, 100*(x-xp)/total,
        100*A/total, 100*P/total, 100*B/total, 100*(P-B)/total
    }' "$stacks"
}

if [ "${1:-}" = "--compute" ]; then
  [ -f "${2:-}" ] || { echo "usage: $0 --compute <cpu-raw-stacks.txt>" >&2; exit 1; }
  csv_header
  compute_shares "$(basename "$2")" "$2"
  exit 0
fi

: "${DISTRO:?Set DISTRO to the XDCL-integrated Gradle installation}"
command -v gradle-profiler >/dev/null || { echo "error: gradle-profiler not on PATH" >&2; exit 1; }
RUNS="${1:-3}"

cd "$ROOT"
mkdir -p "$OUT" gradle-user-home
# Covers the profiler's inspection build and every scenario without its own jvm-args; the
# projects ship -Xmx32736m, which the kernel OOM-kills on machines under ~16 GiB of RAM.
printf 'org.gradle.jvmargs=-Xmx6g -XX:-MaxFDLimit -Dfile.encoding=UTF-8\n' > gradle-user-home/gradle.properties
[ -f "$CSV" ] || csv_header >"$CSV"

for i in $(seq 1 "$RUNS"); do
  echo ">> JFR capture $i/$RUNS ($(date +%H:%M:%S))"
  rm -rf "$OUT/run-$i"
  # --iterations 1: one profiled build per capture (the scenario file says 5 for benchmark
  # runs); three independent one-build captures, not one capture of five merged builds.
  gradle-profiler --profile async-profiler-all \
    --scenario-file java-config.scenarios \
    --gradle-version "$DISTRO" \
    --project-dir java-extra-large-xdcl \
    --output-dir "$OUT/run-$i" \
    --iterations 1 \
    xdcl_blchange_vt
  stacks=$(ls "$OUT"/run-"$i"/*-cpu-raw-stacks.txt 2>/dev/null | head -1)
  [ -n "$stacks" ] || { echo "error: no cpu-raw-stacks.txt in $OUT/run-$i" >&2; exit 1; }
  compute_shares "run-$i" "$stacks" >>"$CSV"
done

echo
echo "== $CSV"
column -s, -t "$CSV"
