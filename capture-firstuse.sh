#!/usr/bin/env bash
# First-use benchmark — the one comparison gradle-profiler cannot model.
#
# "First use" means a fresh checkout on a machine with no Gradle state: an empty Gradle user
# home AND no project-local caches, including the included build-logic's .gradle and build/
# directories (for XDCL that is where the xdclCodegen output lives; for Groovy/Kotlin, the
# compiled convention plugin). gradle-profiler's clear-gradle-user-home-before mutator wipes
# only the user home, and clear-project-cache-before only <project>/.gradle and
# buildSrc/.gradle — neither reaches the included build, so a profiler-modeled run would
# silently keep the compiled build-logic and, for XDCL, skip the codegen its number includes.
#
# Each iteration:
#   1. stops any daemon attached to the benchmark user home, then wipes the user home,
#      <project>/.gradle, build-logic/.gradle and build-logic/build
#   2. runs `classes --dry-run` (pure configuration; cold daemon by construction) with a
#      6 GiB heap pinned on the command line — the projects ship -Xmx32736m and a fresh user
#      home has no gradle.properties to override it
#   3. records wall-clock seconds and the size of the user home the build leaves behind
#
# NOTE: the Groovy and Kotlin legs resolve build-logic dependencies from Maven Central on
# every iteration (fresh user home = empty dependency cache). That is genuinely part of first
# use — an ephemeral CI machine pays it too — but it puts network variance in those numbers.
# XDCL resolves nothing: plugin-development-ecosystem is built into the distribution.
#
# Usage:
#   DISTRO='/path/to/xdcl gradle distribution' ./capture-firstuse.sh [groovy|kts|xdcl|all] [iterations]
#
# Defaults: all dialects, 3 iterations. Budget ~10 min per Kotlin iteration, ~3 min Groovy,
# ~40 s XDCL (~45 min total at the defaults). Run from an otherwise idle machine.
# Output: profile-out-deck-firstuse/firstuse.csv, one build log per iteration alongside it.

set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
GUH="$ROOT/gradle-user-home"
OUT="$ROOT/profile-out-deck-firstuse"
CSV="$OUT/firstuse.csv"

: "${DISTRO:?Set DISTRO to the XDCL-integrated Gradle installation (its bin/gradle is used)}"
[ -x "$DISTRO/bin/gradle" ] || { echo "error: no executable at \$DISTRO/bin/gradle: $DISTRO/bin/gradle" >&2; exit 1; }

WHICH="${1:-all}"
ITERATIONS="${2:-3}"
JVMARGS="-Xmx6g -XX:-MaxFDLimit -Dfile.encoding=UTF-8"

# Portable across GNU and BSD/macOS userlands: no `date +%N`, `du -b` or `numfmt` on macOS.
now_s() { perl -MTime::HiRes=time -e 'printf "%.3f", time'; }
dir_bytes() { echo $(( $(du -sk "$1" | cut -f1) * 1024 )); }

project_for() {
  case "$1" in
    groovy) echo java-extra-large ;;
    kts)    echo java-extra-large-kts ;;
    xdcl)   echo java-extra-large-xdcl ;;
    *) echo "error: unknown dialect '$1' (groovy|kts|xdcl|all)" >&2; exit 1 ;;
  esac
}

stop_daemon() {
  "$DISTRO/bin/gradle" --stop -g "$GUH" >/dev/null 2>&1 || true
}

wipe() {
  local proj="$1"
  stop_daemon
  rm -rf "$GUH" \
         "$ROOT/$proj/.gradle" \
         "$ROOT/$proj/build-logic/.gradle" \
         "$ROOT/$proj/build-logic/build"
}

run_dialect() {
  local dialect="$1" proj
  proj="$(project_for "$dialect")"
  local i start end wall bytes log
  for i in $(seq 1 "$ITERATIONS"); do
    log="$OUT/$dialect-$i.log"
    echo ">> first-use $dialect iteration $i/$ITERATIONS ($(date +%H:%M:%S))"
    wipe "$proj"
    start=$(now_s)
    ( cd "$ROOT/$proj" && "$DISTRO/bin/gradle" -g "$GUH" \
        "-Dorg.gradle.jvmargs=$JVMARGS" -Dorg.gradle.workers.max=8 \
        --dry-run classes ) >"$log" 2>&1
    end=$(now_s)
    wall=$(awk -v a="$start" -v b="$end" 'BEGIN{printf "%.1f", b-a}')
    stop_daemon   # du without a live daemon still writing, and no lingering 6 GiB JVM
    bytes=$(dir_bytes "$GUH")
    echo "$dialect,$proj,$i,$wall,$bytes" >>"$CSV"
    echo "   $wall s, user home $(numfmt --to=iec "$bytes" 2>/dev/null || echo "$bytes B")"
  done
}

mkdir -p "$OUT"
[ -f "$CSV" ] || echo "dialect,project,iteration,wall_clock_s,user_home_bytes" >"$CSV"
trap stop_daemon EXIT

if [ "$WHICH" = all ]; then
  for d in xdcl groovy kts; do run_dialect "$d"; done
else
  run_dialect "$WHICH"
fi

echo
echo "== $CSV"
column -s, -t "$CSV"
