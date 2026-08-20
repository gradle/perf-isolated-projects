package conventions;

/**
 * Shared helper the convention plugin depends on.
 *
 * <p>Benchmarks apply their ABI change here. The convention plugin references it, so a change to
 * this class changes the build-logic jar on every project's plugin classpath, which invalidates
 * each project's compiled build script — the point of a build-logic-change scenario. It is Java in
 * every one of the three builds, so that the ABI change itself is identical work and the DSL of the
 * project scripts stays the only variable.
 */
public final class Support {

    private Support() {
    }

    public static String marker() {
        return "java-extra-large-kts";
    }
}
