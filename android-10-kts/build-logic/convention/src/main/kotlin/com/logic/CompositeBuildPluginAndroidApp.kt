package com.logic

import com.android.build.api.dsl.ApplicationExtension
import org.gradle.api.Plugin
import org.gradle.api.Project
import org.gradle.api.plugins.JavaPluginExtension
import org.gradle.api.tasks.compile.JavaCompile
import org.gradle.jvm.toolchain.JavaLanguageVersion
import org.gradle.jvm.toolchain.JavaToolchainService
import org.gradle.kotlin.dsl.configure
import org.jetbrains.kotlin.gradle.dsl.KotlinAndroidProjectExtension

class CompositeBuildPluginAndroidApp : Plugin<Project> {
    override fun apply(target: Project) {
        with(target) {
            with(pluginManager) {
                apply("com.android.application")
                apply("com.google.devtools.ksp")
                apply("dagger.hilt.android.plugin")
                apply("org.jetbrains.kotlin.plugin.compose")
            }

            extensions.configure<ApplicationExtension> {
                namespace = "com.awesome." + target.name.asProjectNameToNamespace()
                compileSdk = 37
                defaultConfig {
                    applicationId = "com.awesome." + target.name.asProjectNameToNamespace()
                    minSdk = 24
                    targetSdk = 37
                    versionCode = 1
                    versionName = "1.0"
                    testInstrumentationRunner = "androidx.test.runner.AndroidJUnitRunner"
                }
                buildTypes {
                    getByName("release") {
                        isMinifyEnabled = false
                        proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")
                    }
                }
                buildFeatures {
                    compose = true
                }
            }

            extensions.configure<KotlinAndroidProjectExtension> {
                jvmToolchain(23)
            }

            extensions.configure<JavaPluginExtension> {
                toolchain.languageVersion.set(JavaLanguageVersion.of(23))
            }

            // Hilt missing Java Toolchain support https://github.com/google/dagger/issues/4623
            val toolchains = extensions.getByType(JavaToolchainService::class.java)
            tasks.withType(JavaCompile::class.java)
                .matching { it.name.startsWith("hiltJavaCompile") }
                .configureEach {
                    javaCompiler.set(
                        toolchains.compilerFor {
                            languageVersion.set(JavaLanguageVersion.of(23))
                        }
                    )
                }
        }
    }
}
