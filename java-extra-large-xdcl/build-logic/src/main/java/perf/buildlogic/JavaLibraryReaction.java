package perf.buildlogic;

import org.gradle.api.Project;
import org.gradle.api.artifacts.dsl.DependencyHandler;
import org.gradle.api.xdl.Reaction;
import org.gradle.api.xdl.ReactionScope;

import java.util.List;
import java.util.Map;

/**
 * Turns a {@code javaLibrary { }} definition into Gradle configuration: applies {@code java-library}
 * and adds the declared project dependencies to the matching configurations — the equivalent of the
 * Kotlin DSL build's settings-level {@code plugins.apply("java-library")} plus each project's
 * {@code dependencies { api(project(":…")) }}.
 */
public class JavaLibraryReaction implements Reaction<JavaLibrary, Project> {

    @Override
    public void on(JavaLibrary data, Project context, ReactionScope scope) {
        context.getPluginManager().apply("java-library");
        if (data.dependencies().isPresent()) {
            ProjectDependencies dependencies = data.dependencies().get();
            DependencyHandler handler = context.getDependencies();
            addAll(handler, "api", dependencies.api().getOrElse(List.of()));
            addAll(handler, "implementation", dependencies.implementation().getOrElse(List.of()));
        }
    }

    private static void addAll(DependencyHandler handler, String configuration, List<String> paths) {
        for (String path : paths) {
            handler.add(configuration, handler.project(Map.of("path", path)));
        }
    }
}
