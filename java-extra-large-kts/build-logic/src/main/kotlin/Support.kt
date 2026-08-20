package conventions

/**
 * Shared helper the convention plugin depends on.
 *
 * Benchmarks apply their ABI change here: because the convention plugin references it, a change
 * to this class changes the build-logic jar on every project's plugin classpath, which invalidates
 * each project's compiled build script — the whole point of a build-logic-change scenario.
 */
object Support {
    fun marker(): String = "java-extra-large-kts"
}
