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
subprojects {
    project.evaluationDependsOn(":app")
}

subprojects {
    plugins.withId("com.android.library") {
        val androidExtension = extensions.findByName("android")
        if (androidExtension != null) {
            if (androidExtension is com.android.build.gradle.LibraryExtension) {
                androidExtension.compileOptions.sourceCompatibility = JavaVersion.VERSION_17
                androidExtension.compileOptions.targetCompatibility = JavaVersion.VERSION_17
            }

            val getNamespace = androidExtension.javaClass.methods.find {
                it.name == "getNamespace" && it.parameterTypes.isEmpty()
            }
            val setNamespace = androidExtension.javaClass.methods.find {
                it.name == "setNamespace" && it.parameterTypes.size == 1
            }

            val currentNamespace = getNamespace?.invoke(androidExtension) as? String
            if (currentNamespace.isNullOrBlank() && setNamespace != null) {
                setNamespace.invoke(
                    androidExtension,
                    "com.example.${project.name.replace("-", "_")}",
                )
            }
        }
    }

    tasks.withType(org.jetbrains.kotlin.gradle.tasks.KotlinCompile::class.java)
        .configureEach {
            compilerOptions {
                jvmTarget.set(org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17)
            }
        }

    tasks.withType(JavaCompile::class.java).configureEach {
        sourceCompatibility = JavaVersion.VERSION_17.toString()
        targetCompatibility = JavaVersion.VERSION_17.toString()
            }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
