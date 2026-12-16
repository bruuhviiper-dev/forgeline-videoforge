allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

// Redirect all build outputs to E: to avoid filling C: drive
val eBuildDir = file("E:/forgeline-builds/videoforge")
rootProject.layout.buildDirectory.value(
    rootProject.layout.dir(rootProject.provider { eBuildDir })
)

subprojects {
    val subBuildDir = File("E:/forgeline-builds/videoforge").resolve(project.name)
    project.layout.buildDirectory.value(
        project.layout.dir(project.provider { subBuildDir })
    )
}

subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
