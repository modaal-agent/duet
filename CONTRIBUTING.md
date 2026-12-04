# Contributing

This guide is for **contributors to the Duet framework itself**. If you're consuming the framework in an app, start from the [README](README.md).

> **Status: pre-release.** The Swift flavor (`swift/`), the KMP flavor (`kotlin/`), and the toolchain have landed — the `duet` CLI lives in [`duet-tools`](https://github.com/modaal-agent/duet-tools) and the `@CanonicalSum` opt-in in [`duet-macros`](https://github.com/modaal-agent/duet-macros) (one URL-consumable package per repo; the README's repository-family table is the map — these rules govern PRs to every repo in the family). The rules below are the standing contract every PR is reviewed against.

## The contribution gate: the corpus

Duet's correctness story is a recorded conformance corpus — fixtures that both platform lanes (and both core flavors, where the change touches the shared contract surface) must replay **byte-identically**. That corpus is also the contribution gate:

1. **A PR must keep the corpus byte-green.** `duet verify` passes on every lane the change touches. No exceptions, no "flaky, re-run it".

2. **Legitimate behavior changes re-record in the same PR.** `duet record --check` (regenerate-and-fail-if-changed) is the CI drift gate. If your change legitimately alters recorded behavior, run `duet record` and commit the fixture diff — the diff *is* the review artifact. Hand-editing fixtures is never acceptable.

3. **Contract changes are versioned, not slipped in.** The kernel contract, the canonical fixture dialect/schema, and the replay protocol are versioned with the code and are a public commitment. A breaking change to a frozen contract is a major-version event with a migration note — not a patch.

## Development rules

1. **The lockstep rule.** The two core flavors share one contract surface. A delta landing on one flavor without its twin fails CI (`python3 scripts/flavor-lockstep-lint.py` — the twin map and per-pair waivers live in `parity/flavor-parity.yaml`, the generated per-release measurement in `parity/flavor-parity-ledger.md`). If you can only author one side, say so in the PR — maintainers will pair the twin — but the PR does not merge half-landed: an unmatched symbol either gets its twin, or a declared delta with a reason (which is a ledger entry, not an escape hatch).

2. **Deterministic tests, by construction.** No wall-clock time in framework tests — virtual time and turn-control helpers only. A test that flakes under virtual time is a bug in the code or the test, never a reason to widen a timeout.

3. **Swift targets are strict-concurrency-complete.** Shell glue is `@MainActor`-native. No free-floating tasks in framework code — effects run through the kernel, where they are observable and cancellable.

4. **No upsell stubs.** This repo is self-sufficient (see the README's open-boundary section). A CLI verb either works here or does not exist here; PRs adding stubs that advertise external tooling are rejected. Authoring/scaffolding machinery is out of scope for this repository.

5. **Match the established template.** New shell primitives, CLI verbs, and test-support helpers model after the existing ones. Deviate only when the shape genuinely requires it, and say why in the PR.

6. **Keep CI green.** Breakages on `main` block all PRs until fixed.

7. **The published version is the tag — for both flavors, by construction.** Swift: SwiftPM resolves the git tag itself. Kotlin: the tag push triggers `.github/workflows/publish.yml`, which builds with `-PpublishVersion=<tag>` and lands the release on the family's static Maven host (`https://modaal-agent.github.io/maven`) — the version literal in `kotlin/build.gradle.kts` is the *mavenLocal development default only* and nothing published reads it. Cutting `X.Y.Z` therefore means: write the changelog entry, move the dev-default literal to `X.Y.Z-SNAPSHOT` (it names the current line for anyone iterating against mavenLocal), commit, tag that commit, push the tag. A published version is immutable: the publish workflow refuses to overwrite an existing `<artifact>/<version>/` path — a bad release is followed by a new version, never a re-tag.

   The failure the tag-derived scheme exists to prevent: the `0.1.1` cut left `version = "0.1.0-SNAPSHOT"`, so tags `0.1.0` and `0.1.1` published the same mutable coordinate. Nothing in either flavor's build complained — the tags differ in git, and to Maven they are one artifact that the last `publishToMavenLocal` overwrites. An adopter pinned to `0.1.1` built against the `0.1.0` jar and failed at `Unresolved reference` on symbols `0.1.1` had graduated, with no signal pointing at the version. A hand-moved literal can lag the tag; a version passed from the tag cannot.

8. **Docs state the present rule, not the transition.** Pattern pages (`docs/`), contract prose, and README sections are forward-looking: state what the system does and the action the reader takes. Do not frame a rule as a replacement of past practice — "X replaces hand-rolled Y", "previously", "no longer" — the reader has no such past. Historical contrast belongs in the changelog, commit messages, and migration guides, where the change itself is the subject.

9. **Test doubles never live in a product's `Sources/`, `#if DEBUG` included.** A DEBUG gate keeps a double out of release binaries, not out of the module's API surface or its compile graph. A double one test target uses lives in that test target; a double shared across targets or with consumers ships in a dedicated test-support product that only test targets link — `DuetTesting` is that product here: `WorkerTester` ships in it, and the library sources carry zero fakes and zero `#if DEBUG`.

10. **A rename edits the agent skill in the same PR.** `skills/duet/` names this repository's Swift products, Kotlin artifacts and framework symbols. A change that renames or removes one edits `skills/duet/` in the same PR; `scripts/check-skill.sh` fails otherwise (C7, C8). A symbol the skill starts naming goes on the checker's `SYMBOLS` list. Run `scripts/check-skill.sh` and `scripts/check-skill.sh --self-test` before pushing; the `skill` workflow runs both on every PR and every Monday.

11. **A change under `skills/` raises the plugin's version in the same PR.** `skills/` is the root of the Claude Code plugin `duet-ios-android`, and `version` in `skills/.claude-plugin/plugin.json` is the plugin's own semver, independent of this repository's tags. Raise the patch number for a correction, the minor number for new guidance, a new reference or a change to a command the skill tells the agent to run, and the major number when a skill is renamed or removed. A PR that leaves `skills/` unchanged leaves the version. Claude Code installs a plugin update only when the version string changes, so an edit without a raise reaches no user; `scripts/check-skill.sh` fails (C14) when a file under `skills/` changed since the commit that set the current version.

12. **The plugin under `skills/` holds Markdown, text, JSON, YAML and PNG, JPEG, GIF, WebP or ICO images only.** The plugin directory refuses, from an organization it has not verified, a plugin holding any other file, a file that starts with `#!`, a text file that is not UTF-8 or holds a NUL byte, or a package manager configuration file. A command the skill tells the agent to run is a verb of a released tool (`tools/duet`, the duet-tools release binary) or a command of the tree; a helper the skill needs goes into duet-tools as a verb, released before the skill names it. `scripts/check-skill.sh` fails (C15) on a file under `skills/` that the directory refuses.

13. **The skill downloads no code to run, and makes no lasting change outside the user's tree that the user did not start.** The plugin directory's security scan refuses a plugin whose text has the agent fetch code at run time and run it, and its directory policy refuses one that changes the user's own files, settings or hooks without saying so, or installs another plugin, a marketplace or a pack of skills without asking. The skill names such a step to the user and links its instructions: installing the duet CLI in a tree without `tools/duet` (duet-tools' install instructions), copying a tutorial tree or running its checks (duet-tutorials' README), installing a companion skill or plugin, registering `duet mcp` in their MCP settings, adding to `PATH` or a shell startup file, changing the global git configuration or hooks. The skill runs the tree's own tools at the tree's pins; running the wrapper at another tag through `DUET_TOOLS_REF` downloads that release and is the user's call. Install commands for people belong in the README, not under `skills/`. `scripts/check-skill.sh` fails (C16) on a file under `skills/` that names such a command.

## Licensing of contributions

Duet is MIT-licensed. Contributions are accepted under the same terms (inbound = outbound); submitting a PR means you agree your contribution is licensed under the [MIT License](LICENSE). There is no CLA.

## Code style

- Copyright header: `// Copyright (c) 2026 Modaal.dev`
- MIT license reference in the header
- Swift: strict concurrency complete; public surface documented
- Kotlin: `commonMain`-first for core code; platform source sets only for genuinely platform-bound adapters

## Building

The Swift flavor is a standard SPM package — the manifest sits at the repo root
(so `.package(url:)` resolves it), sources under `swift/`:

```sh
swift build            # all four targets, Swift 6 language mode (strict concurrency)
swift test             # the framework suites; replays swift/Tests/parity/fixtures
REGEN_FIXTURES=1 swift test   # re-record the suite's own fixtures (then review the diff)
```

The KMP flavor:

```sh
cd kotlin && ./gradlew test   # the KMP suites (pure KMP — no Android SDK needed)
```

The framework's test fixtures live in `swift/Tests/parity/fixtures/` and are governed by
the same corpus rules as a consuming app's: build products of the scenario record modes,
never hand-edited, byte-stable under the ONE pretty writer
(`PrettyWriterStabilityTests` enforces this; the Kotlin flavor ships no pretty writer —
its record modes emit compact artifacts that the CLI materializes, `duet write-fixtures`).
Test-runner machine artifacts land in `swift/Tests/parity/.runs/` (gitignored).

The flavor-lockstep lint (development rule 1) needs only python3:

```sh
python3 scripts/flavor-lockstep-lint.py                 # coverage + pair surfaces + ledger freshness
python3 scripts/flavor-lockstep-lint.py --write-ledger  # regenerate parity/flavor-parity-ledger.md
```

The `duet` CLI itself is developed in [`duet-tools`](https://github.com/modaal-agent/duet-tools)
(a separate package, which resolves this repo by URL at an exact tag).

CI runs exactly the commands above: this repo's gate is `.github/workflows/ci.yml`
(both flavor suites + the flavor-lockstep lint); the adopter-facing parity template
ships in [`ci/`](ci/README.md).
