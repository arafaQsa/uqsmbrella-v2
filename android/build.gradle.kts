import com.android.build.api.variant.LibraryAndroidComponentsExtension

// BEGIN uqsmbrella: compileSdk لكل مكتبات الإضافات ---------------------------
// نستخدم plugins.withId (وليس afterEvaluate الذي يفشل لأن المشاريع تُقيَّم مبكراً)،
// ونطبّق القيم داخل finalizeDsl كي لا تُستبدل بقيم build.gradle الخاصة بكل إضافة.
// هذه الكتلة يجب أن تسبق evaluationDependsOn الموجودة في القالب.
subprojects {
    plugins.withId("com.android.library") {
        extensions.configure<LibraryAndroidComponentsExtension>("androidComponents") {
            finalizeDsl { lib ->
                lib.compileSdk = (System.getenv("UQ_COMPILE_SDK") ?: "35").toInt()
                val currentMin = lib.defaultConfig.minSdk ?: 1
                if (currentMin < 24) {
                    lib.defaultConfig.minSdk = 24
                }
                // إضافات قديمة بلا namespace (مطلوب في AGP 8+).
                if (lib.namespace.isNullOrEmpty()) {
                    lib.namespace = project.group.toString().ifEmpty {
                        "dev.uqsmbrella.${project.name.replace('-', '_')}"
                    }
                }
            }
        }
    }
}
// END uqsmbrella ---------------------------------------------------------------

allprojects {
    repositories {
        google()
        maven("https://maven-central.storage-download.googleapis.com/maven2/")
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

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
