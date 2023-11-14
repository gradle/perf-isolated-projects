plugins {
    alias(libs.plugins.androidLibrary)
}

android {
    namespace = "com.example.myapplication.libB"
    compileSdk = 34

    defaultConfig {
        minSdk = 24
        targetSdk = 34
    }
}

Thread.sleep(5000) // Simulation of work