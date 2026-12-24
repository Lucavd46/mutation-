// CI et machines dont Maven Central refuse les téléchargements (429 « Too Many Requests ») :
// le miroir officiel de Google passe en premier, les dépôts habituels restent en secours.
// Installation : copier dans ~/.gradle/init.d/. L'application n'en dépend pas.
val miroir = "https://maven-central.storage-download.googleapis.com/maven2/"

fun RepositoryHandler.ajouter() {
    maven { name = "miroirMavenCentral"; setUrl(miroir) }
}

beforeSettings {
    pluginManagement.repositories {
        ajouter()
        gradlePluginPortal() // dépôt par défaut, perdu dès qu'un autre est déclaré
    }
    dependencyResolutionManagement.repositories { ajouter() }
}

// Les constructions incluses (outils Flutter) interdisent les dépôts déclarés par projet.
if (gradle.parent == null) {
    allprojects {
        buildscript.repositories.ajouter()
        repositories.ajouter()
    }
}
