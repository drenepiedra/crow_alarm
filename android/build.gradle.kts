allprojects {
    repositories {
        // Repositorio de los artefactos del motor Flutter (primero, para no
        // depender de dl.google.com, que devuelve 502 en esta red). Se limita
        // al grupo io.flutter para que Gradle no lo consulte por otras libs.
        maven {
            url = uri("https://storage.flutter-io.cn/download.flutter.io")
            content { includeGroup("io.flutter") }
        }
        // Mirrors que funcionan desde esta red (dl.google.com devuelve 502).
        maven { url = uri("https://maven.aliyun.com/repository/google") }
        maven { url = uri("https://maven.aliyun.com/repository/central") }
        maven { url = uri("https://maven.aliyun.com/repository/public") }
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
    // Algunos plugins antiguos (flutter_fgbg 0.3.0, que usa el paquete alarm)
    // declaran compileSdk 28, incompatible con las versiones actuales de AGP.
    afterEvaluate {
        val androidExt = extensions.findByName("android") ?: return@afterEvaluate
        for (name in listOf("setCompileSdkVersion", "setCompileSdk")) {
            val method = androidExt.javaClass.methods.firstOrNull {
                it.name == name && it.parameterTypes.size == 1
            } ?: continue
            try {
                method.invoke(androidExt, 36)
                break
            } catch (_: Exception) {
            }
        }
    }
}
subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
