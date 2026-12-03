#!/usr/bin/env bash
# Collects every measurement of the XDCL performance deck that is not yet backed by a
# multi-iteration series, so each figure can report a median over >=3 builds instead of a
# single wall-clock run. Run from the repository root on an otherwise idle machine —
# budget ~3.5-4 h with the defaults (overnight-sized):
#
#   DISTRO='/path/to/xdcl gradle distribution' ./collect-deck-data.sh
#
# Stages, in order (skip one with SKIP_<STAGE>=1):
#   COLDVT    cold daemon, no CC, compiled scripts cached ("Cold configuration" figure).
#             xdcl runs first AND last (A/B/A bracket: this box drifts ~1 s between
#             sessions, and the cross-DSL gaps here are seconds, not multiples). ~40 min.
#   HEAP3G    the -Xmx3g pins backing the "GC-thrash at 3 GiB" note.            ~20 min.
#   BLVT      build-logic change, no CC ("Build-logic change" figure). The Kotlin leg is
#             ~9 min/build; script caches are pruned first and an inode guard aborts the
#             stage rather than let a run die like the original n=3 Kotlin series
#             (each ABI change writes a fresh script-cache generation).         ~60 min.
#   BLIP      build-logic change + IP re-runs: Groovy with 5 warm-ups (its original series
#             was still trending down at iteration 5), Kotlin with pruned caches.  ~50 min.
#   JFR       3x async-profiler capture + CPU-share computation (capture-jfr-shares.sh).
#                                                                               ~10 min.
#   FIRSTUSE  fresh-checkout wall-clock runs (capture-firstuse.sh). Runs LAST because it
#             wipes the benchmark Gradle user home.                             ~45 min.
#
# Tunables: KTS_BLVT_ITERATIONS (3), KTS_BLIP_ITERATIONS (3), JFR_RUNS (3),
#           FIRSTUSE_ITERATIONS (3).
#
# Output: profile-out-deck-*/ per run (gitignored), plus profile-out-deck-summary.txt with
# the per-scenario medians to lift into the deck.

set -uo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
cd "$ROOT"

: "${DISTRO:?Set DISTRO to the XDCL-integrated Gradle installation}"
[ -x "$DISTRO/bin/gradle" ] || { echo "error: no executable at \$DISTRO/bin/gradle" >&2; exit 1; }
command -v gradle-profiler >/dev/null || { echo "error: gradle-profiler not on PATH" >&2; exit 1; }

mkdir -p gradle-user-home
# Covers the profiler's inspection build and every scenario without its own jvm-args; the
# projects ship -Xmx32736m, which the kernel OOM-kills on machines under ~16 GiB of RAM.
# Scenario jvm-args (the 3g pins) still win: they travel as a command-line -D.
printf 'org.gradle.jvmargs=-Xmx6g -XX:-MaxFDLimit -Dfile.encoding=UTF-8\n' > gradle-user-home/gradle.properties

FAILURES=()

bench() { # <out-suffix> <project-dir> <scenario> [extra profiler args...]
  # PRUNE=1 clears the compiled-script caches first (with an inode guard sized by
  # NEED_INODES): every ABI-change build writes a fresh script-cache generation for all
  # 8190 scripts (~165k inodes for Groovy, more for Kotlin), and a series that outgrows the
  # filesystem dies mid-run with "No space left on device" while gigabytes are still free.
  local out="profile-out-deck-$1" proj="$2" scen="$3"; shift 3
  if [ -f "$out/benchmark.csv" ] && grep -q ',MEASURE,' "$out/benchmark.csv"; then
    echo "== $out already collected — skipping"
    return 0
  fi
  if [ "${PRUNE:-}" = 1 ]; then
    # Prune BEFORE the guard: the whole point is reclaiming the previous leg's generations,
    # and guarding first aborts on exactly the pressure the prune is about to relieve.
    prune_script_caches
    inode_guard "${NEED_INODES:-1300000}" || return 1
  fi
  rm -rf "$out"
  gradle-profiler --benchmark \
    --scenario-file java-config.scenarios --csv-format long \
    --gradle-version "$DISTRO" --project-dir "$proj" \
    --output-dir "$out" "$@" "$scen"
}

prune_script_caches() {
  # Groovy compiled scripts live in groovy-dsl (NOT "scripts" — a wrong name here fails
  # silently in bash and the Groovy generations then exhaust the filesystem's inodes).
  rm -rf gradle-user-home/caches/*/kotlin-dsl gradle-user-home/caches/*/groovy-dsl
  return 0
}

inode_guard() { # <needed-inodes> — abort the leg while it can still fail cleanly
  local need="$1" free
  if df --output=iavail . >/dev/null 2>&1; then
    free=$(df --output=iavail . | tail -1 | tr -d ' ')
  else  # BSD/macOS df: ifree is the 7th column of `df -i`
    free=$(df -i . | awk 'NR==2 { print $7 }')
  fi
  if [ "$free" -lt "$need" ]; then
    echo "error: only $free inodes free on $(pwd), need $need for the coming script-cache generations" >&2
    return 1
  fi
}

stage_coldvt() {
  bench coldvt-xdcl-a java-extra-large-xdcl xdcl_cold_vt   || return 1
  bench coldvt-groovy java-extra-large      groovy_cold_vt || return 1
  bench coldvt-kts    java-extra-large-kts  kts_cold_vt    || return 1
  bench coldvt-xdcl-b java-extra-large-xdcl xdcl_cold_vt   || return 1  # A/B/A drift bracket
}

stage_heap3g() {
  bench heap3g-xdcl java-extra-large-xdcl xdcl_cold_vt_3g || return 1
  # The kts 3g median should sit far above its 6g median (~2x in the original sweep) — if
  # they match, the heap pin did not reach the daemon; do not use the numbers. An outright
  # "Java heap space" failure is itself the finding (observed 2026-08-31: the build OOMs at
  # 3 GiB on the current distro rather than thrashing), so it does not fail the stage.
  bench heap3g-kts java-extra-large-kts kts_cold_vt_3g \
    || echo "note: kts at 3 GiB failed — likely Java heap space; see profile-out-deck-heap3g-kts/profile.log"
}

stage_blvt() {
  bench blvt-xdcl java-extra-large-xdcl xdcl_blchange_vt || return 1
  PRUNE=1 NEED_INODES=1500000 \
    bench blvt-groovy java-extra-large groovy_blchange_vt || return 1
  PRUNE=1 bench blvt-kts java-extra-large-kts kts_blchange_vt \
    --warmups 1 --iterations "${KTS_BLVT_ITERATIONS:-3}" || return 1
}

stage_blip() {
  # xdcl re-measured here so the whole blchange+IP figure comes from one distro build.
  bench blip-xdcl java-extra-large-xdcl xdcl_blchange_ip || return 1
  # 3 warm-ups, not 2: the original Groovy series was still trending down at iteration 5.
  # 8 builds is also the inode ceiling for one Groovy series (~165k inodes per generation).
  PRUNE=1 NEED_INODES=1500000 \
    bench blip-groovy java-extra-large groovy_blchange_ip --warmups 3 --iterations 5 || return 1
  PRUNE=1 bench blip-kts java-extra-large-kts kts_blchange_ip \
    --warmups 1 --iterations "${KTS_BLIP_ITERATIONS:-3}" || return 1
}

stage_jfr() {
  DISTRO="$DISTRO" ./capture-jfr-shares.sh "${JFR_RUNS:-3}"
}

stage_firstuse() {
  DISTRO="$DISTRO" ./capture-firstuse.sh all "${FIRSTUSE_ITERATIONS:-3}"
}

run_stage() { # <NAME> <fn>
  local name="$1" fn="$2" skip_var="SKIP_$1" start rc
  if [ "${!skip_var:-}" = 1 ]; then
    echo "== stage $name skipped ($skip_var=1)"
    return 0
  fi
  echo "== stage $name starting $(date '+%F %H:%M:%S')"
  start=$(date +%s)
  "$fn"; rc=$?
  echo "== stage $name $( [ $rc -eq 0 ] && echo done || echo FAILED ) after $(( ($(date +%s) - start) / 60 )) min"
  [ $rc -eq 0 ] || FAILURES+=("$name")
  return 0
}

median_ms() { # reads ms values on stdin, prints median in seconds
  sort -n | awk '{ v[NR] = $1 }
    END { if (!NR) { printf "-"; exit }
          printf "%.1f", (NR % 2 ? v[(NR+1)/2] : (v[NR/2] + v[NR/2+1]) / 2) / 1000 }'
}

summarize() {
  {
    echo "Collected $(date '+%F %H:%M:%S') — medians over MEASURE iterations (seconds)"
    local csv scen n total cfg
    for csv in profile-out-deck-*/benchmark.csv; do
      [ -f "$csv" ] || continue
      scen=$(awk -F, 'NR==2 { print $1 }' "$csv")
      n=$(awk -F, '$4=="MEASURE" && $6=="total execution time"' "$csv" | wc -l)
      total=$(awk -F, '$4=="MEASURE" && $6=="total execution time" { print $7 }' "$csv" | median_ms)
      cfg=$(awk -F, '$4=="MEASURE" && $6 ~ /ConfigureBuild/ { print $7 }' "$csv" | median_ms)
      printf "%-58s n=%-3s total=%-8s config=%-8s %s\n" "$scen" "$n" "$total" "$cfg" "${csv%/benchmark.csv}"
    done
    for extra in profile-out-deck-firstuse/firstuse.csv profile-out-deck-jfr/shares.csv; do
      if [ -f "$extra" ]; then echo; echo "-- $extra"; column -s, -t "$extra"; fi
    done
    if [ ${#FAILURES[@]} -gt 0 ]; then echo; echo "FAILED stages: ${FAILURES[*]}"; fi
  } | tee profile-out-deck-summary.txt
}

run_stage COLDVT   stage_coldvt
run_stage HEAP3G   stage_heap3g
run_stage BLVT     stage_blvt
run_stage BLIP     stage_blip
run_stage JFR      stage_jfr
run_stage FIRSTUSE stage_firstuse

echo
summarize
[ ${#FAILURES[@]} -eq 0 ]
