# The apps layout: several apps in one tree

A tree in the apps layout holds one or more apps that share features. Each app has its own bundle
identifier and `applicationId`, and is one of four kinds:

| Kind (`template`) | Platforms | The app's parts | Its features' logic |
| --- | --- | --- | --- |
| Kotlin Multiplatform (`duet-kmp`) | iOS, Android or both | `apps/<app>/core`; `apps/<app>/ios` with the `<App>Kit` package when it has iOS; `apps/<app>/android` when it has Android | `subtrees/<feature>/core`, Kotlin `commonMain` |
| Swift (`duet-swift-ios`) | iOS | `apps/<app>/ios`; no core and no kit | `subtrees/<feature>/ios/<Feature>Feature`, a Swift package |
| Kotlin (`duet-kotlin-android`) | Android | `apps/<app>/android`; no core | `subtrees/<feature>/android/logic`, a plain JVM module; for a feature a Kotlin Multiplatform app also contains, its `core`, which the host takes through the core's `jvm()` target |
| twins (`duet-twins`) | iOS and Android | `apps/<app>/ios` as a Swift app's, `apps/<app>/android` as a Kotlin app's; no core | the Swift package on iOS; on Android `android/logic`, or `core` for a feature a Kotlin Multiplatform app also contains |

`.modaal/project.json` names each app's kind in `apps.<app>.template`, and `tools/duet doctor`
checks each app's parts against its kind. When `doctor` reports `duet-kotlin-android` as a template
it does not model, the tree's duet-tools pin predates apps of several kinds: move
`parity/duet-tools.ref` to the newest tag (`tools/duet pins --latest` names it) and read the
"Adopting" section of each release it crosses. A feature lives once, whichever apps contain it. One Gradle build sits at the repository root once any app has Android or a core.

## Recognize it

The tree has `apps/<app>/`, `subtrees/<feature>/`, `shared/`, `parity/scripts/layout-check.py` and
`"layout": 2` in `.modaal/project.json`. `parity/manifest.yaml` names `kotlinReplayRunner:
:tools:replay-runner` once any app has Android or a core, and `replayRunner: tools/Replay` once the
tree has a Swift app or a twins app with an iOS part. `<app>` is the app's directory name under `apps/` (its id), `<App>` the app's name,
`<feature>` the feature's directory name and `<Feature>` its name.

## Where each part is

| Part | Path | Gradle project |
| --- | --- | --- |
| a feature's Kotlin Multiplatform logic | `subtrees/<feature>/core/src/commonMain/kotlin/…` | `:subtrees:<feature>:core` |
| its tests (scenario, fakes, golden replays) | `subtrees/<feature>/core/src/jvmTest/kotlin/…` | |
| a feature's Swift logic, with its scenario under `Tests/` | `subtrees/<feature>/ios/<Feature>Feature`, a Swift package | |
| its binding in a Swift or twins app: the builder and the view shell | `subtrees/<feature>/ios/<Feature>Node`, a Swift package | |
| a feature's JVM logic for Kotlin and twins apps only | `subtrees/<feature>/android/logic`, `src/main` and `src/test` | `:subtrees:<feature>:android:logic` |
| its SwiftUI views, for every iOS app | `subtrees/<feature>/ios/<Feature>UI`, a Swift package | |
| its Compose screen, for every Android host | `subtrees/<feature>/android/ui` | `:subtrees:<feature>:android:ui` |
| a Kotlin Multiplatform app's core: the app's feature list and its own cross-platform code | `apps/<app>/core` | `:apps:<app>:core` |
| an app's Android host | `apps/<app>/android` | `:apps:<app>:android` |
| an app's Xcode project | `apps/<app>/ios/`: `xcodegen.yml`, the app target's folder `<App>/`, the composition package `<App>Main`, and for a Kotlin Multiplatform app the kit package `<App>Kit` | |
| an app's own Swift package (in a Kotlin Multiplatform app, one that imports the kit) | `apps/<app>/ios/<Module>` | |
| shared Kotlin modules (telemetry, services, theming) | `shared/core/<module>` | `:shared:core:<module>` |
| shared Compose modules | `shared/android/<module>` | `:shared:android:<module>` |
| shared Swift packages (Theming) | `shared/ios/<Module>` | |
| the Kotlin replay runner | `tools/replay-runner` | `:tools:replay-runner` |
| the Swift replay runner | `tools/Replay`, a Swift package | |
| the manifest, specs, fixtures, design tokens | `parity/` | |

A feature's manifest row names the logic its apps run, and the Gradle root is the repository, so
the project paths above are the ones `tools/duet` derives from the rows. A twins app counts as a
Swift app on iOS and as a Kotlin app on Android:

| The feature's apps | Its logic | Manifest row |
| --- | --- | --- |
| Swift apps only | `ios/<Feature>Feature` | `swift:` |
| Kotlin Multiplatform apps, with or without Kotlin apps | `core` | `kotlin: subtrees/<feature>/core/src/commonMain/kotlin/…` |
| Kotlin apps only | `android/logic` | `kotlin: subtrees/<feature>/android/logic/src/main/kotlin/…` |
| Swift apps and Kotlin Multiplatform or Kotlin apps | the Swift package, and `core` or `android/logic` | `swift:` and `kotlin:`, a twin row |

A twin row stays a twin: its `scenario:` names the side that records the fixtures, and the other
side replays them. A feature whose logic is in `android/logic` moves to `core` when a Kotlin
Multiplatform app first contains it: the sources move from `src/main` to `src/commonMain` and the
tests from `src/test` to `src/jvmTest`, the module becomes multiplatform with a `jvm()` target, and
every line that named `:subtrees:<feature>:android:logic` names `:subtrees:<feature>:core`.
`tools/duet verify --feature <feature>` checks the move. The module's place sets its Kotlin core, so
the manifest needs no `kotlinCore:` key ([scenarios-and-fixtures.md](scenarios-and-fixtures.md)).

## An app's feature list

Each kind lists the features it contains in one place:

- a Kotlin Multiplatform app: the `api(project(":subtrees:<feature>:core"))` lines in `commonMain`
  of `apps/<app>/core/build.gradle.kts`;
- a Swift app: the `<Feature>Node` products its `<App>Main` package depends on;
- a Kotlin app: its host's `implementation(project(":subtrees:<feature>:android:logic"))` or
  `:subtrees:<feature>:core` lines;
- a twins app: both of the last two lists, each naming only the features whose row has that side's
  logic.

A Kotlin Multiplatform app's Android host takes every feature's logic through the core, and its iOS
app links the core as the `<App>Kit` XCFramework. While the app has an iOS part, each of the core's
lines has an `export(...)` line in the framework block: `export` is not transitive, so a feature that
is linked and not exported is invisible from Swift.

A feature whose reducer owns a route (a host that shows child screens) names the cores of the
features that route shows. That is the one dependency between feature cores, and a tree writes it
by hand. An app's core lists every feature its listed features reach this way: an app that contains
`checkout`, whose route shows `cart`, lists `cart` too. Add the reached features to an app before
the feature that reaches them.

## Dependencies point inward

`parity/scripts/layout-check.py` checks each build file and package manifest against these rules
and runs in the host lane:

- An app's core names features' cores and `shared/core` modules. An app's host names its own core,
  features' Android modules, `shared/android` and `shared/core` modules. A Kotlin or twins app has
  no core, so its host lists its features itself and names their `android/logic` modules or cores.
- A feature's core names `shared/core` modules and, for a route, the cores of its route's features.
  A feature's `android/logic` names `shared/core` modules and, for a route, other features' cores
  and `android/logic` modules. A feature's `android/ui` names the feature's own core or
  `android/logic`, `shared/android` and `shared/core` modules.
- An app's Swift packages name, by path, the app's own packages, `shared/ios/*` and
  `subtrees/*/ios/*`. A feature's Swift packages name the feature's own packages and `shared/ios/*`;
  `shared/ios` packages name `shared/ios/*`. Neither declares a `binaryTarget`: they import no kit.
- Nothing in `shared/` or `subtrees/` names an app, and no app names another.

It also compares four lists and names each line one of them lacks: each core's features with its
`export` lines; each core's features with the features they reach; each host's screens
(`:subtrees:<feature>:android:ui`) with the app's features, which are its core's list or, for an app
with no core, the host's own feature lines; and each `mocks:` row keyed `<feature>_<app>_…` with
that app's features.

A package belongs in `shared/ios/` when it imports nothing from an app's kit, and in
`apps/<app>/ios/` when it does. A package the app and its extension (a widget) both use follows the
same rule.

## Adding a feature to another app

For a Kotlin Multiplatform app:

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

For a Swift app, the app's `<App>Main` depends on `subtrees/<feature>/ios/<Feature>Node` and mounts
it. For a Kotlin app, the host depends on the feature's `android/logic` module (or its `core`) and
`android/ui`, and mounts the screen. When the app's kind needs logic the feature lacks, add that
side first, which makes the row a twin: the new side replays the recorded fixtures, and the port is
complete when `tools/duet verify --feature <feature>` passes.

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

`scripts/assemble_kit.sh <app>` builds a Kotlin Multiplatform app's kit; the Apple boundary lane
(`parity/scripts/apple-boundary-lane.sh <app>`) replays the fixtures through it. CI runs one iOS
job and one Android job per app. `scripts/checks.sh` without `--app` runs the per-app lanes for
every app; its host and codegen lanes are project-wide.
