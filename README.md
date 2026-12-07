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

The `java-library` plugin is applied through a `java-conventions` precompiled script plugin in an
included `build-logic` build, exported to every project via `plugins { id 'java-conventions' apply
false }` in the settings and applied by a `gradle.lifecycle.beforeProject` callback. That export is
what puts the build-logic jar on each project's plugin classpath — so an ABI change in `build-logic`
invalidates every project's compiled build script, which is what a build-logic-change benchmark is
supposed to measure. Changing the settings script instead recompiles only that one script and leaves
all 8190 project scripts served from the compiled-script cache.

The convention references a small Java `Support` class, which is the ABI-change target benchmarks
mutate. It is Java in all three builds so that the change itself is identical work, leaving the DSL
of the project scripts as the only variable.

### java-extra-large-kts

Same as `java-extra-large`, but uses Kotlin DSL — including the `build-logic` convention plugin,
written as a precompiled `.gradle.kts` script plugin.

### java-extra-large-xdcl

Same as `java-extra-large-kts` — same project structure, same dependency graph, functionally
equivalent — but declared with XDCL, Gradle's declarative configuration language, instead of the
Kotlin DSL. One `build.gradle.xdl` per project (8190 of them, including the root) and a
`settings.gradle.xdl` with the same 6237 `include` entries.

Everything the Kotlin DSL build does imperatively is declared instead: each project writes

```
javaLibrary {
  dependencies {
    api [":module08:module841:module2"]
  }
}
```

and a single declarative plugin — `java-library-conventions`, in the included `build-logic` build —
applies `java-library` and wires those project dependencies. `build-logic` follows the standard XDL
plugin layout: a `.xdls` schema, a `<plugin-id>.xdl` plugin descriptor, and one
`Reaction<JavaLibrary, Project>`, built by the distribution's `plugin-development-ecosystem`. There
is no `build.gradle[.kts]` anywhere in the build.

Running it needs an XDCL-integrated Gradle distribution — stock Gradle cannot evaluate
`*.gradle.xdl`. Point `--gradle-version` at the distribution's install image. That same
distribution runs `java-extra-large-kts` unchanged, so benchmark both sides with it and the DSL
stays the only variable.

The procedure that reproduces the comparison from a gradle/gradle checkout and an XDL checkout,
with its script, is in the XDL repository: `contributing/performance-measurements.md` and
`perf/gradle-configuration/measure.py` of gradle/xdcl. The script holds its own scenarios and
needs only the three `java-extra-large*` builds of this repository.

Configuration-time scenarios for the comparison are in
[java-config.scenarios](./java-config.scenarios) — cold daemon throughout, in three families
(no configuration cache, configuration-cache miss, build-logic change), with one scenario group
per project so all three DSLs can be measured against each other:

```bash
DISTRO='/path/to/gradle-xdcl/packaging/distributions-full/build/bin distribution'

gradle-profiler --benchmark --scenario-file java-config.scenarios --csv-format long \
  --gradle-version "$DISTRO" --project-dir java-extra-large      --group groovy

gradle-profiler --benchmark --scenario-file java-config.scenarios --csv-format long \
  --gradle-version "$DISTRO" --project-dir java-extra-large-kts  --group kts

gradle-profiler --benchmark --scenario-file java-config.scenarios --csv-format long \
  --gradle-version "$DISTRO" --project-dir java-extra-large-xdcl --group xdcl
```

See the heap-sizing note at the top of that file: the projects ship `-Xmx32736m`, but 4 GiB is
enough for either side and a smaller machine will have the kernel kill the daemon long before
the JVM would collect.
