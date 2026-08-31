pluginManagement {
    includeBuild("build-logic")
    repositories {
        google()
        mavenCentral()
        gradlePluginPortal()
    }
}
plugins {
    id("com.gradle.develocity") version "4.5.0"
}

develocity.buildScan.termsOfUseUrl = "https://gradle.com/help/legal-terms-of-use"
develocity.buildScan.termsOfUseAgree = "yes"

rootProject.name = "android-10-kts"

dependencyResolutionManagement {
    repositoriesMode.set(RepositoriesMode.FAIL_ON_PROJECT_REPOS)
    repositories {
        google()
        mavenCentral()
    }
}

 include (":core:push")
 include (":feature:contact")
 include (":feature:login")
 include (":feature:identity")
 include (":domain:checkout")
 include (":domain:cart")
 include (":repository:user")
 include (":repository:profile")
 include (":repository:feed")
 include (":model:comment")
include (":app:app")
