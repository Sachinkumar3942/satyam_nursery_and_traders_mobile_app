buildscript {
    repositories {
        google()
        mavenCentral()
    }
    dependencies {
        // This is the specific line needed for Firebase
        classpath("com.google.gms:google-services:4.4.0")
    }
}
allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

val newBuildDir: Directory =
    rootProject.layout.buildDirectory
        .dir("../../build")
        .get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}

// =========================================================
// --- NAMESPACE & COMPILER FIX FOR KOTLIN DSL ---
// =========================================================
subprojects {
    afterEvaluate {
        val androidExtension = extensions.findByName("android")
        if (androidExtension != null) {
            // 1. Namespace Fix
            try {
                val getNamespaceMethod = androidExtension.javaClass.getMethod("getNamespace")
                val currentNamespace = getNamespaceMethod.invoke(androidExtension)
                if (currentNamespace == null) {
                    val setNamespaceMethod = androidExtension.javaClass.getMethod("setNamespace", String::class.java)
                    setNamespaceMethod.invoke(androidExtension, project.group.toString())
                }
            } catch (e: Exception) {
                // Ignore if the extension doesn't support namespaces
            }

            // 2. The Hammer Fix: Force Compile SDK 36 on all old packages!
            try {
                val setCompileSdkVersionMethod = androidExtension.javaClass.getMethod("setCompileSdkVersion", Int::class.java)
                setCompileSdkVersionMethod.invoke(androidExtension, 36)
            } catch (e: Exception) {
                try {
                    val setCompileSdkMethod = androidExtension.javaClass.getMethod("setCompileSdk", Int::class.java)
                    setCompileSdkMethod.invoke(androidExtension, 36)
                } catch (e2: Exception) {
                    // Ignore
                }
            }
        }
    }
}

// Evaluation happens here, so our hook above successfully catches it!
subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}