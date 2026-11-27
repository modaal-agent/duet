# The apps layout: several apps in one tree

A Kotlin Multiplatform tree in the apps layout holds one or more apps that share features. Each app
has its own bundle identifier and `applicationId`, its own Kotlin core, Android host and Xcode
project; a feature lives once, whichever apps contain it. One Gradle build sits at the repository
root.

## Recognize it

The tree has `apps/<app>/core`, `subtrees/<feature>/core`, `shared/`, a `settings.gradle.kts` at
the repository root, `parity/scripts/layout-check.py`, and `kotlinReplayRunner: :tools:replay-runner`
in `parity/manifest.yaml`. `<app>` is the app's directory name under `apps/` (its id), `<App>` the
app's name, `<feature>` the feature's directory name and `<Feature>` its name.

## Where each part is

| Part | Path | Gradle project |
| --- | --- | --- |
| a feature's logic | `subtrees/<feature>/core/src/commonMain/kotlin/…` | `:subtrees:<feature>:core` |
| its tests (scenario, fakes, golden replays) | `subtrees/<feature>/core/src/jvmTest/kotlin/…` | |
| its SwiftUI views | `subtrees/<feature>/ios/<Feature>UI`, a Swift package | |
| its Compose screen | `subtrees/<feature>/android/ui` | `:subtrees:<feature>:android:ui` |
| an app's core: the app's feature list and its own cross-platform code | `apps/<app>/core` | `:apps:<app>:core` |
| an app's Android host | `apps/<app>/android` | `:apps:<app>:android` |
| an app's Xcode project | `apps/<app>/ios/`: `xcodegen.yml`, the app target's folder `<App>/`, the kit package `<App>Kit`, the composition package `<App>Main` | |
| an app's own Swift package (one that imports the kit) | `apps/<app>/ios/<Module>` | |
| shared Kotlin modules (telemetry, services, theming) | `shared/core/<module>` | `:shared:core:<module>` |
| shared Compose modules | `shared/android/<module>` | `:shared:android:<module>` |
| shared Swift packages (Theming) | `shared/ios/<Module>` | |
| the Kotlin replay runner | `tools/replay-runner` | `:tools:replay-runner` |
| the manifest, specs, fixtures, design tokens | `parity/` | |

A feature's manifest row names its core: `kotlin: subtrees/<feature>/core/src/commonMain/kotlin/…`
and `scenario: subtrees/<feature>/core/src/jvmTest/kotlin/…/<Feature>ScenarioTest.kt`. The Gradle
root is the repository, so the project paths above are the ones `tools/duet` derives from those
rows.

## An app's core is its feature list

The `api(project(":subtrees:<feature>:core"))` lines in `commonMain` of
`apps/<app>/core/build.gradle.kts` are the features the app contains. The Android host takes every
feature's logic through the core, and the iOS app links the core as the `<App>Kit` XCFramework.
While the app has an iOS part, each of those lines has an `export(...)` line in the framework block:
`export` is not transitive, so a feature that is linked and not exported is invisible from Swift.

A feature whose reducer owns a route (a host that shows child screens) names the cores of the
features that route shows. That is the one dependency between feature cores, and a tree writes it
by hand. An app's core lists every feature its listed features reach this way: an app that contains
`checkout`, whose route shows `cart`, lists `cart` too. Add the reached features to an app before
the feature that reaches them.

## Dependencies point inward

`parity/scripts/layout-check.py` checks each build file and package manifest against these rules
and runs in the host lane:

- An app's core names features' cores and `shared/core` modules. An app's host names its own core,
  features' Android modules, `shared/android` and `shared/core` modules.
- A feature's core names `shared/core` modules and, for a route, the cores of its route's features.
  A feature's Android modules name its own core, `shared/android` and `shared/core` modules.
- An app's Swift packages name, by path, the app's own packages, `shared/ios/*` and
  `subtrees/*/ios/*`. A feature's Swift packages and `shared/ios` packages name `shared/ios/*` only
  and declare no `binaryTarget`: they import no kit.
- Nothing in `shared/` or `subtrees/` names an app, and no app names another.

It also compares four lists and names each line one of them lacks: each core's features with its
`export` lines; each core's features with the features they reach; each host's screens
(`:subtrees:<feature>:android:ui`) with its core's features; and each `mocks:` row keyed
`<feature>_<app>_…` with that app's core's features.

A package belongs in `shared/ios/` when it imports nothing from an app's kit, and in
`apps/<app>/ios/` when it does. A package the app and its extension (a widget) both use follows the
same rule.

## Adding a feature to another app

1. Add the features it reaches to that app first (the section above).
2. In `apps/<app>/core/build.gradle.kts`, add the feature's `api(project(...))` line and, when the
   app has an iOS part, its `export(...)` line.
3. In the app's Android host, depend on `:subtrees:<feature>:android:ui` and mount the screen.
4. In the app's Xcode project, depend on `subtrees/<feature>/ios/<Feature>UI` from the composition
   package and mount the store in the app's shell; the shell and the mount that supplies the
   environment live in each app that contains the feature
   ([composition-and-shells.md](composition-and-shells.md)).
5. Run the checks below.

The feature's logic, scenario and fixtures do not change: one recording serves every app.

## Variants

A variant shares its base app's core, Android host and Xcode project, and installs as its own
app: an Android product flavor of the base's host and an iOS target in the base's `xcodegen.yml`,
each with its own identifier. A variant contains the base's features. Files that differ per
variant go in the flavor's source set (`apps/<base>/android/src/<flavor>/`) and in the target's own
folder (`apps/<base>/ios/<Variant>/`); a Firebase config file is one of them.

## Commands

The checks and scripts take the app's id where a step is per app. A tree that carries
`scripts/checks.sh` runs every lane through it:

```sh
tools/duet verify
./gradlew :subtrees:checkout:core:jvmTest
./gradlew :apps:shop:android:assembleDebug
scripts/assemble_kit.sh shop
scripts/checks.sh --lane ios --app shop
python3 parity/scripts/layout-check.py
```

`scripts/assemble_kit.sh <app>` builds that app's kit; the Apple boundary lane
(`parity/scripts/apple-boundary-lane.sh <app>`) replays the fixtures through it. CI runs one iOS
job and one Android job per app. `scripts/checks.sh` without `--app` runs the per-app lanes for
every app; its host and codegen lanes are project-wide.
