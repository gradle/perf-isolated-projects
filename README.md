# Isolated Projects Benchmarks

Projects and scenarios for benchmarking Isolated Projects.

## Android Studio Sync

Various scenarios for Sync are located in [android-sync.scenarios](./android-sync.scenarios).

They require:

- Gradle Profiler `v0.23.0-alpha-2` or later
- Java 23 toolchain

Run Sync benchmarks from the root of this repository, and not from the project directory.
You want the Gradle User Home directory used for benchmarks to be located outside of the project directory.
By default it is created relative to the current directory (where you run Gradle Profiler from).

```bash
gradle-profiler --benchmark \
  --scenario-file android-sync.scenarios \
  --project-dir android-100-kts \
  --studio-install-dir '/path/to/Applications/Android Studio.app' \
  --gradle-version 9.2.0-rc-1 \
  --csv-format long \
  resync_st_scr_change_pip_warm
```

Pass `--build-ops-trace` if you want to capture build operations trace.

Use `--group resync_st_scr_change_warm` instead of a scenario name to run all scenarios in the group.
See available groups in the scenario file.

To run Sync benchmarks on projects with Groovy DSL, modify the scenario file by replacing
`settings.gradle.kts` with `settings.gradle` and `build.gradle.kts` with `build.gradle`.

## Java

### java-extra-large

A java-only replica of [perf-android-extra-large](https://github.com/gradle/perf-android-extra-large). Every project is
a `java-library`. Contains ~6k subprojects.

### java-extra-large-kts

Same as `java-extra-large`, but uses Kotlin DSL
