# Changelog

## [0.7.1] — 2026-12-05

`WorkerTester.finish()` in the Swift flavor's `DuetTesting` waits until the
worker's `run()` returns, bounded by time. In 0.7.0 it counted 10,000 yields
of the test's own task, and on Xcode 27.2 that count ran out before some
workers settled. No API is removed. `Duet`, `DuetShells` and `DuetReplay` are
unchanged, and so is every Kotlin artifact: a Kotlin consumer pinned to
`0.7.0` can stay there.

The tag also carries the agent skill, its Claude Code plugin, its gate and
its eval cases, below. They reach users without a tag: Claude Code reads the
plugin's own version, 1.5.1, from `main`, and `npx skills` reads the default
branch.

### Changed — `WorkerTester.finish()` waits for `run()`, bounded by time

`cancelAndSettle()` and `finish()` cancel the worker's task, then suspend
until `run()` returns or the timeout passes on a `KernelClock`, whichever
comes first. The default is five seconds on `LiveClock`:

```swift
await tester.finish()                                  // fails after 5 s
await tester.finish(timeoutNanoseconds: 1_000_000_000) // a 1 s bound
await tester.finish(clock: testClock)                  // reach the bound with testClock.advance
```

A worker that settles returns as soon as `run()` does, so the bound decides
only when a worker that never returns fails the test. Such a worker fails at
the bound; it does not hang the test.

A count of the test's yields bounded no time. `start()` runs the worker on the
global executor, and its teardown hops to actors and to the main actor, so its
turns do not follow the test task's yields. On Xcode 27.2, with the iOS 27.2
simulator in a 4-core VM, `finish()` failed in 3 of 4 runs of two adopter
apps' suites, each time in a different test, for workers that park on
`untilCancelled()` and return once cancelled.

`cancelAndSettle(maxYields:)` and `finish(maxYields:)` remain, deprecated,
with the 0.7.0 behavior. A call that passes no `maxYields` gets the time
bound.

The Kotlin twin keeps its yield loop: under `runTest`,
`start(backgroundScope)` runs the worker's coroutine on the test scheduler,
so each yield gives it a turn.

### Added — the `duet` agent skill

`skills/duet/SKILL.md` teaches a coding agent the three project shapes (the
Kotlin Multiplatform flavor, the Swift flavor, twins) and the apps layout, a
tree with several apps that share features, each a Kotlin Multiplatform,
Swift, Kotlin or twins app, the rules every tree
holds, the feature loop and its commands, the family pins, duet-services, the
Kotlin core on the iPhone, and the action for each diagnostic the `duet` CLI
prints. Nine references under `skills/duet/references/` hold the detail:
`model.md`, `scenarios-and-fixtures.md`, `composition-and-shells.md`,
`kotlin-on-apple.md`, `cli.md`, `services.md`, `troubleshooting.md`,
`worked-examples.md` and `apps-layout.md`. The skill names no version; it reads the tree's pins.

The skill runs the `duet` CLI through the tree's `tools/duet`, at the tree's
`parity/duet-tools.ref`; in a tree without the wrapper, the user installs the
CLI at that pin from duet-tools' install instructions, which
`references/cli.md` links, and the skill runs it by the path they give. It
checks a tree's pins with `tools/duet pins` and `tools/duet pins --latest`,
verbs of duet-tools 0.37.0 and newer; in a tree pinned below 0.37.0 it reads
the pins from the tree's files and the tags with `git ls-remote`. The skill
ships no script: the plugin holds Markdown, JSON and its icon. It downloads
no code to run, and makes no lasting change outside the user's tree that the
user did not start: it names the kotlin-ksp-mocks and swift-sourcery-templates
skills to the user instead of installing them, shows the `duet mcp` settings
entry instead of writing it, leaves `PATH` and the shell startup files alone,
leaves copying a tutorial tree and running its checks to the user, and clones
the tutorials only to read them, in a scratch directory.

Install it in Claude Code with `/plugin marketplace add modaal-agent/duet`
and `/plugin install duet-ios-android@modaal-duet`, in other agents with
`npx skills add modaal-agent/duet`, or by copying `skills/duet/` into an
agent's skills directory. The README's "Agent skill" section lists every
channel.

### Added — the plugin

`.claude-plugin/marketplace.json` declares the marketplace `modaal-duet`,
whose one plugin, `duet-ios-android`, has its root at `skills/`, so an install
copies the skill and nothing else. `skills/.claude-plugin/plugin.json` names
the one skill, the listing icon and the listing's documentation, privacy
policy, terms of service and support links, and sets the plugin's version,
1.5.1. The version changes only with a change under `skills/` (CONTRIBUTING
rule 11): a duet release that leaves the skill unchanged leaves the plugin's
version, and an installed plugin updates when the version changes. The
plugin directory refused 1.3.0: its skill told the agent to install two packs
of skills with `npx skills add`, without asking the user. 1.4.0 names them to
the user instead, asks before downloading the CLI, and shows the MCP entry
rather than writing it (CONTRIBUTING rule 13). 1.5.0 downloads no code to
run, the category the directory's security scan refuses as "loads code or
instructions from outside the plugin": the user installs the CLI from
duet-tools' instructions, the skill reads the pins from the tree's files
where 1.4.0 ran the wrapper at an unpinned newer tag through
`DUET_TOOLS_REF`, and copying a tutorial tree or running its checks is the
user's step. 1.5.1 says that `WorkerTester`'s `finish()` waits until `run()`
returns, where 1.5.0 said it yields.

### Added — the skill's gate

`scripts/check-skill.sh` runs sixteen checks over `skills/duet/`, the
manifests and the eval cases:

- the frontmatter and each file's length, and every link;
- every product, artifact and symbol the skill names, against this
  repository and duet-services' newest tag;
- every `duet` verb and MCP tool the skill names, against duet-tools' newest
  tag;
- every diagnostic it quotes, against duet-tools' tags: one only an older
  tag prints is reported as a note;
- every command in a fenced block;
- that a change under `skills/` raised the plugin's version;
- that every file under `skills/` is Markdown, text, JSON, YAML or a PNG,
  JPEG, GIF, WebP or ICO image, starts with no `#!`, and is not a package
  manager configuration file (CONTRIBUTING rule 12);
- that no file under `skills/` names a command that downloads code to run
  (a raw source URL, a release-asset URL, `curl -o`, `wget`, a download piped
  into an interpreter, a script applied from a URL, the wrapper run through
  `DUET_TOOLS_REF`), installs a pack of skills, a plugin or a marketplace,
  registers an MCP server, or changes the user's git configuration, hooks,
  shell startup files or Gradle `init.d` (CONTRIBUTING rule 13).

`--self-test` turns each check red on a seeded violation.
`.github/workflows/skill.yml` runs both on a push to `main`, on pull
requests and every Monday. A duet-tools or duet-services release that renames
a verb, an MCP tool or a product fails the weekly run. CONTRIBUTING rule 10:
a change that renames or removes a product, an artifact or a symbol the skill
names edits `skills/duet/` in the same pull request.

### Added — eval cases

`evals/` holds nine prompts for `claude plugin eval`, each run with and
without the plugin. `evals/README.md` lists them and records the first
round's results.

## [0.7.0] — 2026-08-30

Swift-only in effect: the kernel's `Store` is now a `HostedObservation`, so
`StoreHost.adopt(_:)` takes it. The Kotlin half is byte-identical to `0.5.0` —
no API, behavior or byte-format change on that flavor — and Kotlin consumers
pinned `0.5.0` can stay there.

One item needs a read before a Swift consumer moves its pin: a module that
declares its own `extension Store: HostedObservation`, or its own `cancel()` on
`Store`, now collides with the framework's. Delete the local declaration — the
framework's `cancel()` is `teardown()`, which is what a local one had to be.

### Added — `Store` conforms to `HostedObservation`

Cancelling a store cancels its in-flight effects, which is what a `StoreHost`
asks of an observation, so `adopt(_:)` takes a store and hands it back for
assignment the way `host(_:)` does:

```swift
override func bind() {
  // Registered first, so it unwinds last: whatever the shell adopts on top of
  // the store stops before the store cancels its effects.
  host.adopt(store)

  host.adopt(
    StateTransitions(state: store.$state) { [weak self] _, state in
      self?.apply(state)
    })
}
```

`host(_:)` is unchanged and reads best where the shell creates the kernel store
in place. Reach for `adopt(_:)` in a shell whose store may be the kernel's or a
mirror of a store running in another runtime: a mirror is a `HostedObservation`
too, its `cancel()` stops the runtime behind it, and one line covers both — the
shell's `bind()` then reads the same whichever it holds.

The Kotlin flavor has no twin: its kernel store cannot implement an interface
declared in the shells module, so `host(store)` is that flavor's one spelling.
The reason is stated at the conformance; the lockstep ledger's symbol sets are
unchanged, because `cancel` is `HostedObservation`'s requirement on both
flavors already.

`ShellGlueTests` carries the receipt: an adopted store's in-flight effect stops
at `teardownAll()`, and what the shell adopted after the store unwinds first.

## [0.6.0] — 2026-08-26

Swift-only in effect: `DuetShells` gains `AnyActionHandler`, and `Relay` drops
its `Sendable` conformance. The Kotlin half is byte-identical to `0.5.0` — no
API, behavior or byte-format change on that flavor — and Kotlin consumers
pinned `0.5.0` can stay there.

One item needs a read before a Swift consumer moves its pin: the `Relay`
conformance removal below.

### Added — `AnyActionHandler` in `DuetShells`

`AnyActionHandler<A>` is the view→shell event-forwarding value: an erased
callback a shell hands to the view it mounted, built against a weak owner.

```swift
presenter.saveRequested = AnyActionHandler(self) { shell, _ in
  shell.store.send(.saveTapped)
}

// in the view
Button("Save") { saveRequested?.invoke() }
```

The owner is held weakly, so an invocation arriving after the mount tears down
is a no-op and the handler adds no reference back to the shell. `mapHandler`
composes a handler with a transform applied on the way in, and the `A == Void`
specialization invokes without an argument. `docs/composition.md` states when
to reach for this and when to reach for `Relay`.

The Kotlin flavor has no twin by design: a plain `((Event) -> Unit)?` carries
the same duties there. The reason is declared in `parity/flavor-parity.yaml`
and counted in the ledger.

### Changed — `Relay` is no longer `Sendable`

`Relay` was declared `@unchecked Sendable`; it now carries no `Sendable`
conformance, so the compiler checks that a relay stays in the isolation domain
that formed it. Nothing else about the type changes: `sink`, `send` and
`bindSink` keep their signatures and existing assignments compile unchanged.

**What to check before moving your pin.** A relay stored in a `Sendable` type,
captured by a `@Sendable` closure, or passed to another actor stops compiling.
The fix that keeps the check is `@MainActor` on the type that holds it — a
global-actor-isolated type is implicitly `Sendable`. Every `Relay` in every
tree checked before this cut — this repo's own tests included — is confined to
the main actor or to synchronous test code.

### Changed — `bindSink` builds its weak hold through `AnyActionHandler`

`bindSink(owner:_:)` constructs an `AnyActionHandler` and installs its invoke
as `sink`, so the weak-owner capture is written once in the module. The
observable contract is unchanged — the same weak hold, the same drop after the
owner goes away, the same drop before wiring — and `RelayTests` is unedited
across this release as the receipt.

Verified before the cut: the Swift lane (70 tests) and the flavor-lockstep lint
(23 pairs, 25 singles, 41 open deltas).

## [0.5.0] — 2026-08-25

Kotlin-only in effect: the build toolchain moves to Kotlin 2.4.10, Gradle
9.7.1 and JDK 25. No API changes, no behavior changes, no byte-format changes
on either flavor — the Swift half is byte-identical to `0.4.0`, and Swift
consumers pinned `exact: "0.4.0"` can stay there.

Two things a Kotlin consumer has to match before moving its pin, both
consequences of the compiler and toolchain move rather than of any source
change here.

### Changed — the toolchain: Kotlin 2.4.10, Gradle 9.7.1, JDK 25

`kotlin` 2.4.10, `coroutines` 1.11.0, `serialization` 1.11.0, `skie` 0.10.14,
every module's `jvmToolchain(25)`, and the wrapper at Gradle 9.7.1. The
wrapper now also carries `distributionSha256Sum`, so the distribution it
downloads is verified before it is unpacked; a version bump and its digest
move together from here on.

**Your build JVM must be a 25.** The published `-jvm` variants are compiled to
class-file major 69. A consumer building on a Java 21 JVM cannot read them.

**Your Kotlin must be 2.4 or newer.** The Apple `.klib` artifacts are emitted
by the 2.4 compiler and carry its ABI version; a 2.3 compiler will not consume
them. The reverse direction is unaffected — this release's own build resolves
and compiles against `0.4.0`'s 2.3-built klibs, so a project can move its
Kotlin version first and its Duet pin second.

Verified before the cut: the Kotlin lane (92 tasks — the JVM suites, the
macosArm64 / iosArm64 / iosSimulatorArm64 klibs, every SKIE task and the
consumer-receipt frameworks), the Swift lane (64 tests), and the
flavor-lockstep lint (23 pairs, 24 singles, 41 open deltas).

## [0.4.0] — 2026-08-20

Additive on both flavors: `Relay` gains `bindSink`, and the two mock engines
are bound to one written member vocabulary. No existing declaration changes
shape, no behavior changes, and the byte formats are untouched — a consumer
moving its pin from `0.2.1` to `0.4.0` recompiles unchanged.

### Added — `Relay` binds a sink to a weak owner

`bindSink(owner) { owner, event in … }` on Swift and
`bindSink(owner) { owner, event -> … }` on Kotlin set `sink` to a closure that
holds the owner weakly and hands it back to the handler. Events sent after the
owner goes away are dropped, the same way events sent before wiring are. Reach
for it where the capture is the owning store, shell, or worker; assign `sink`
directly where the capture is not an owner object (a method reference, a
closure over values, a deliberate strong capture). The weak hold buys a
different thing per flavor and each doc comment says which: an ARC cycle broken
across the mount on Swift, a torn-down owner left collectible on Kotlin.
Additive — `sink` stays public and existing assignments are unchanged.

### Added — the mock dialect is a contract page

`contracts/mock-dialect-v1.md` binds the two mock engines — the Swift
template bundle (swift-sourcery-templates) and the Kotlin KSP processor
(kotlin-ksp-mocks, `dev.modaal:mocks-processor`) — to ONE generated member
vocabulary: `<fn>CallCount`/`<fn>Args`/`<fn>Handler`, the property
counters, the subject/channel stream shape, the constructor-seeded bag,
and the exact unset-handler failure string. Each engine's test suite pins
the strings; changing the dialect is a versioned contract event landing in
both engines together.

## [0.3.0] — 2026-08-18

Kotlin-only in effect: the Maven publication goes live. No API, behavior or
byte-format change on either flavor; Swift consumers pinned `exact: "0.2.1"`
can stay put.

### Added — the Kotlin artifacts are published

- `dev.modaal.duet:*` releases are served from the family's static Maven
  repository, `https://modaal-agent.github.io/maven`. Consumers add one
  repository block (see `kotlin/README.md`, "Consuming") and pin the release
  version — mavenLocal is no longer required to resolve the framework.
- `.github/workflows/publish.yml`: a release-tag push stages the publication
  set with the version DERIVED FROM THE TAG (`-PpublishVersion=<tag>`),
  asserts the set is complete (all seven coordinates — `kernel` + its four
  per-target coordinates, `kernel-test`, `shells-compose`), refuses to
  overwrite an already-published version, and lands the release as one
  commit on the host. `kotlin/scripts/publish-maven.sh` is the same path run
  locally for a rehearsal.

### Changed — the version literal is the dev default only

`kotlin/build.gradle.kts` reads `version` from `-PpublishVersion` and falls
back to the `-SNAPSHOT` literal, which now serves only `publishToMavenLocal`
iteration. A published coordinate cannot lag a hand-moved literal
(CONTRIBUTING, Development rules §7 — rewritten for the tag-derived scheme).

## [0.2.1] — 2026-08-17

Patch. No API, behavior or byte-format change on either flavor: comments,
documentation and one lint banner only. Per CONTRIBUTING §7 this cut moves the
Kotlin Maven coordinate to `0.2.1-SNAPSHOT`, so the tag and the coordinate stay
distinguishable.

### Changed — the sources and contracts read for a reader outside the project

Comment and prose references to identifiers a reader of this repository cannot
resolve — plan sections, wave and gate labels, rule numbers from a document
that does not ship here — are replaced by the statement each one referenced.
Marks that resolve inside the published repository are unchanged: `CONTRIBUTING
§7`, `contracts/serialization.md §4`, each contract document's own layer,
stage, and failure-rule labels.

Two consequences a consumer can see, both textual: `DuetTesting`'s scenario
DSL documents the no-conditionals rule by stating it rather than by naming it,
and `parity/flavor-parity.yaml`'s waiver reasons — which the lockstep lint
renders verbatim into `parity/flavor-parity-ledger.md` — read the same way.

### Changed — the CI template ships without private-phase steps

`ci/adopter-parity.yml` drops the job-level `GH_TOKEN`, the framework checkout
step and the commented local-path rewrite: an adopter's manifests resolve the
framework by URL at the tag they pin, and `tools/duet` downloads the released
toolchain binary anonymously. `ci/README.md` follows. `ADAPT` markers stay;
`PRIVATE-PHASE` markers are gone from the shipped template.

## [0.2.0] — 2026-08-04

Kotlin-only. A minor, not a patch: the testing surface gains a whole dialect
(chain authoring) and the flavor-parity map retires a recorded single — the
pre-1.0 convention keeps surface growth of this size on the minor lane. Swift
consumers pinned `exact: "0.1.x"` are unaffected. Per CONTRIBUTING §7, this cut
moves the Kotlin Maven coordinate to `0.2.0-SNAPSHOT` — consumers bump their
version catalog alongside their family ref.

### Added — chain authoring, Kotlin dialect (`kernel-test`)

`ChainScenario.kt` — the Kotlin twin of `DuetTesting/ChainScenario.swift`,
retiring the flavor-lockstep single whose recorded reason gated exactly this
offering (*"a ChainScenario mirror gates any Kotlin-only authoring
offering"*):

- **`ChainNode`** (key + seed + reducer + the three explicit serializers — the
  `ChainRunner.node` precedent) and a **`chainScenario { … }`** builder with
  `whenAction` / `hop` / `then` / `thenEffects`. The Swift `Hop` closure's
  explicit parameter type — the type the recorded delegate payload is decoded
  as — becomes an explicit `delegateSerializer` parameter, matching the
  dialect's explicit-serializer style.
- **`ChainScenarioRunner.record`** emits the COMPACT canonical artifact under
  `parity/.runs/record/kotlin/` (the CLI materializes through the one pretty
  writer; this flavor still ships no on-disk pretty writer). **`verify`**
  byte-gates node seeds against `initialStates`, per-step node + action (drift
  is `structure` with a regen hint), the `linkToNext` markers, and
  `expectedEffects` — with the same deferred-then contract and failure shapes
  as `ScenarioRunner` (the shared formatter golden is unchanged).
- The JVM's erased generics cannot fail Swift's typed box cast, so the per-run
  box registry pins each node key to its declaring `ChainNode` handle — a
  second handle sharing a key is an authoring error (receipt in
  `ChainScenarioRunnerTest`). Call-site lines ride the stack-frame channel and
  `source` is explicit, as in the feature dialect.
- The Kotlin corpus gains its own chain self-gate
  (`kotlin/parity/fixtures/chain-ping-pong.fixture.json`), behaviorally
  byte-identical to the Swift lane's twin — only `scenario.source` and step
  `line` metadata differ, by construction.

Validated against a migrating adopter's frozen chain corpus: Kotlin-authored
chains (including a four-node, three-hop escalation seam) verify byte-exactly
against fixtures recorded by the Swift DSL, and drifted-seed / edited-hop
negative controls fail as `structure`.

## [0.1.2] — 2026-08-03

Kotlin-only, additive. Swift consumers pinned `exact: "0.1.1"`/`"0.1.0"` are
unaffected. Per CONTRIBUTING §7, this cut moves the Kotlin Maven coordinate to
`0.1.2-SNAPSHOT` — consumers bump their version catalog alongside their family
ref.

### Added — the common canonical Instant (kernel)

`CanonicalInstantSerializer` over `kotlin.time.Instant`, registered
contextually for ALL targets in `CanonicalSerializers.module` — the
multiplatform canonical date the platform hook's KDoc owed. The wire
form is byte-identical to the JVM `InstantMillisSerializer`
(`yyyy-MM-dd'T'HH:mm:ss.SSS'Z'`, sub-millisecond digits truncated), proven by
`CanonicalInstantCrossSerializerTest`; the first consumer is the reference
adopter's capture feature, whose committed fixtures are the external byte
validation. The JVM-only `java.time.Instant` registration is unchanged —
JVM-authored twin corpora keep resolving it.

## [0.1.1] — 2026-07-30

Kotlin-only, additive. Swift consumers pinned `exact: "0.1.0"` are unaffected
and need not re-pin; the Kotlin artifacts keep the `0.1.0-SNAPSHOT` mavenLocal
coordinate until the real Maven publication (the coordinate is the swap point,
the tag is the record).

### Added — the graduation pair (`shells-compose`)

The graduation review (2026-07-30), decided: the two per-app ×1 pieces an
app-scale adopter's Android build-out flagged as graduation candidates move
into the framework; the scaffold-emitted Android app tree is their second
consumer.
The AGP question was decided the other way — **the framework stays
Android-SDK-free**: both types are pure JVM, and the boundary rule stands
("the framework ends where `android.*` begins" — Android consumers resolve
the JVM variants, kernel's recorded stance).

- **`RestoredSpineBox<Spine>`** — the Kotlin twin of the Swift flavor's
  restoration bracket (it rides in `DuetShells/RouteSpineCodec.swift`):
  one-shot process-death spine holder — `take` drains, `discard` settles on
  a funnel mount, `place` is the first-write-wins late-delivery path. Closes
  the ledger's recorded Swift-only delta for the type.
- **`RetainedRoot<T>`** — the retained carrier, promoted from mechanics
  receipt to API: an `InstanceKeeper.Instance` owning the logical scope and
  the composition root, pinning the teardown ORDER (component before scope).
  With it, essenty `instance-keeper` is **promoted from test-scope substrate
  to an `api` dependency** — a deliberate amendment of the recorded
  "substrate, not API" stance. iOS has no twin by platform design (the
  ledger records the single).

## [0.1.0] — 2026-07-29

The first tagged code release: the Swift-flavor extraction — the framework's
first code drop, the KMP flavor's packaging, and the toolchain.
This tag is the anchor for URL-based SPM consumption
(`.package(url: "…/duet.git", exact: "0.1.0")`); pre-1.0, breaking changes
land in minor versions with no deprecation cycle, so consumers pin exact and
re-pin deliberately.

### Fixed — kotlin-authored scenarios can record from scratch (A1's gate run surfaced it)

- **`kernel-test` first-record semantics** (kotlin lane): `verifyOrRecord`'s
  verify half now reads the just-recorded compact artifact in a regen run
  (mirroring the Swift runner, whose record mode writes the fixture file and
  then verifies it), and `FixtureRunner.run` skips — with a note — a replay
  whose committed fixture doesn't exist yet during a regen run (this lane's
  artifacts are materialized by the CLI AFTER the test process exits, so on a
  repo's FIRST record the committed file cannot exist). Until now unreachable:
  the framework's own corpus is committed, and twin-flavor adopters
  author scenarios Swift-side only — a single-source (KMP-flavor) adopter's
  first `duet record` hit both paths. (In the family: duet-tools learned
  kotlin-only manifests — no `swift:` twins → the Swift lane and its coverage
  half don't apply, `record` defaults to the kotlin runner, and KMP modules'
  lane task is `jvmTest`, since a KMP module has no aggregate `test` task —
  plus the manifest-level `replayRunner:` key for repos whose replay glue
  lives outside every feature package.)

### Fixed — the GA-toolchain floor, and a case-collision the floor work surfaced (post-S5b)

- **DuetTesting compiles on the GA toolchain line** (verified: Xcode 26.6 /
  Swift 6.3.3 — the adopter floor; the runtime products always compiled on
  26.x). The 6.3 sending analysis reported a phantom use-after-send at
  KernelTrace's lockstep yield — the element is forwarded exactly once, which
  Swift 6.4 proves unaided — now suppressed by a documented one-line
  `nonisolated(unsafe)` binding at that yield. The swift CI job is a two-lane
  matrix (macos-26 pinned to 26.6 + xcode-27's default beta), fail-fast off.
- **(family: duet-tools) the CLI's module renamed `duet` → `DuetCLI`** — the
  product, binary, and `swift run duet` are unchanged. A module literally
  named `duet` collides case-insensitively with the `Duet` library module, so
  on default (case-insensitive) APFS — every hosted CI runner, most machines —
  the toolchain package could not build at all, under any toolchain. Masked
  until now by a case-sensitive dev volume.

### Added — CI templates and the verification MCP surface

- **`ci/`** — the adopter parity template (`adopter-parity.yml`: spec-fixture
  lint → `duet verify` → `duet record --check`, with the private-phase steps
  marked for wholesale deletion at publication) plus `ci/README.md`; this repo
  and duet-tools each gained their own `.github/workflows/ci.yml` running
  exactly the CONTRIBUTING "Building" commands. The workflows first execute on
  GitHub at the public flip; a receipt run on 2026-07-25 proved every one of
  them green from clean clones of the three open repos — adopter corpus verify
  122/122 dual-lane, `record --check` zero-churn, both flavor suites, both
  lints — with no consuming-toolchain bits in the loop.
- **`duet mcp`** (in the family: duet-tools) — the standalone agent surface
  — a stdio MCP server over the same verification
  verbs (`duet_verify`/`duet_record`/`duet_explain`/`duet_materialize`/
  `duet_scope`), hand-rolled JSON-RPC, zero new dependencies. Tool results are
  the verbs' `--json` reports (returned as `structuredContent` too); the
  authoring verbs are deliberately not served. One `mcpServers` entry gives
  any agent harness the toolchain.

### Added — the flavor-lockstep lint, the parity ledger, and the workers page

- **`scripts/flavor-lockstep-lint.py`** — the framework's own contract surfaces
  are now twin-mapped (`parity/flavor-parity.yaml`: 22 pairs, 22 declared
  single-flavor files across kernel/replay/shells/testing) and gated: a public
  symbol landing on one flavor without its twin fails the lint unless a per-pair
  delta is declared with a reason. Coverage is closed — a NEW production file on
  either flavor fails until the map says what it is. Errors are self-teaching
  (each names the fix: mirror the symbol, or declare the delta).
- **`parity/flavor-parity-ledger.md`** — generated per-release measurement (LOC
  and open deltas per flavor, per surface; regenerate with `--write-ledger`,
  freshness gated by the default lint run). The dual-flavor revisit trigger now
  fires on a number, not a vibe. First measurement: 22 pairs, 36 open deltas —
  all of them named idioms (casing, argument-label flattening, sealed-case
  types, result-builder plumbing), zero semantic divergences.
- **`docs/workers.md`** — the worker pattern page: `Working`, the
  `StoreHost.adopt` bracket, `WorkerTester` and its leak guarantee, the named
  ingress shapes, and the logical-tests-only stance.

### Changed — the toolchain moves to its own repo; the ceremony killer lands

- **`tools/` extracted to [`modaal-agent/duet-tools`](https://github.com/modaal-agent/duet-tools)**
  — SwiftPM resolves one URL package per repository root, and the toolchain now
  carries a tool-side swift-syntax pin (the codegen verb), which must never
  enter a library consumer's graph. This repo is again a single, zero-dependency
  URL-consumable package; the README's repository-family table is the map.
- **The Swift ceremony killer shipped** (in the family, not this repo):
  `duet canonical-sum [--check]` in duet-tools — zero-config scan for enums
  declaring the `CanonicalSumCodable` marker protocol (this repo's kernel; its
  sentinel defeats SE-0295 silent synthesis, so a missing generated file fails
  at the enum declaration), one committed `…Serialization.generated.swift` per
  source, **regen folded into `duet record`** and **drift into
  `duet record --check`** (§2.2's "no separate pipeline step") — and the
  `@CanonicalSum` macro as the SUPPORTED OPT-IN in
  [`modaal-agent/duet-macros`](https://github.com/modaal-agent/duet-macros)
  (its own repo: a macro pins swift-syntax into every consumer graph). Both
  vehicles assemble from **one emission rule-set** (`CanonicalSumEmission`,
  exported by duet-tools) — no copy-paste twins survive; the **arms'
  lockstep gate** pins the same worst-case enum byte-for-byte in both repos'
  tests, so an emission change must consciously update both in one commit.

### Changed — one §6 writer

- **The §6 pretty writer has exactly ONE implementation** —
  `DuetReplay.ReplayCanonical.prettyCanonicalString` (XCTest-free, hosted by the
  CLI and by `DuetTesting`'s facade). The Kotlin flavor ships **no pretty writer
  at all**: `CanonicalJson.prettyCanonicalString` and the unconsumed
  `BoundaryReplay.prettyCanonicalize` are deleted from `:kernel`. The Kotlin
  record mode now emits COMPACT canonical document artifacts under
  `parity/.runs/record/kotlin/`; the CLI materializes them into §6 fixture files
  (`duet record --platform kotlin`, or the new `duet write-fixtures` verb for a
  framework repo's own corpus). The on-disk form cannot drift per flavor by
  construction — the `PrettyWriterParity`-class proof pairs retire with the twin
  (the Swift-side receipt survives as `PrettyWriterStabilityTests`).
- **`duet writer-check` retired** — the probe verb's job is done: the
  CLI-side writer IS the writer, and `duet record --check` is its standing byte
  gate. Chain-schema regeneration is covered by receipt: an
  unscoped `duet record` regenerates the full corpus — 46 leaf + 15 chain
  fixtures — byte-identically through the one writer.
- `kotlin/` root build gains the `-PregenFixtures=1` → `duet.regenFixtures`
  system-property mapping (the same channel an adopter repo wires — env vars do
  not survive the Gradle daemon boundary).

### Added — the `duet` CLI (`tools/duet`)

- **The open toolchain CLI**, extracted from the reference adopter’s
  `tools/verify` and renamed to its real verb surface: `duet verify` (meta-checks
  + both platform lanes in parallel + the coverage gate), `duet record`
  (scenario-driven fixture regeneration; `--check` = the CI drift gate),
  `duet explain`, `duet materialize`, `duet protocol-run` (the flavor-neutral
  replay-protocol lane — leaves AND chains through the one `reduce` op;
  `--runner` drives any conforming flavor runner), and `duet writer-check`
  (retires when the writer move lands). Its own SPM package under
  `tools/` — library consumers never resolve it; zero third-party dependencies.
- **Repo-layout neutrality**: the CLI discovers the adopter repo root via
  `parity/fixtures` and derives the platform roots from the repo's own parity
  manifest (the `swift:` path prefix before `/Sources/`; the first component of
  the `kotlin:` path) — no hardcoded tree shape, no machine-specific SDK
  fallback (the Android SDK is repo/machine config: `local.properties` sdk.dir
  or the caller's ANDROID_HOME; the CLI adds neither).
- **One compact writer**: the CLI's byte-gate currency is `DuetReplay`'s
  `ReplayCanonical` — the same writer the replay servers run — so the CLI cannot
  drift from the flavor it gates (G1). The §6 pretty writer lives CLI-side,
  proven byte-identical against the reference corpus by `writer-check`.

### Added — the KMP flavor (`kotlin/`)

- **`dev.modaal.duet:kernel`** — the KMP flavor's core (commonMain): the
  `Store` runtime, `Effect` as data, the `KernelClock` seam, canonical
  serialization (the multiplatform writer, the derived
  `CanonicalSumSerializer` + registry convention, the pinned configuration,
  platform Instant/UUID serializers), and the boundary adapters — the
  registry-driven replay surface (`ReplayFeature`/`ReplayRegistry`/
  `BoundaryReplay`/`ReplayServer`) and `SpineBoundary` (spine persistence as
  core String functions). Targets: JVM (the host lane Android consumers
  resolve) + the Apple slices aggregated into the `DuetKernel` XCFramework
  (SKIE route; static). One kernel alignment fell out of the cross-flavor kernel gate, exactly
  as designed: **handler invocation moved into `execute`** (synchronous with
  effect start, matching the Swift flavor) — the `cancel-in-flight` restart
  interleaving is unreachable otherwise.
- **`dev.modaal.duet:kernel-test`** — the host-lane test support (JVM): the
  scenario DSL (feature dialect + branch expansion) and record/verify runners
  ported from the reference corpus (the lane's SOLE WRITER; regen via
  `REGEN_FIXTURES=1` / `-Dduet.regenFixtures=1`), fixture replay with
  first-divergence reporting, run reports, `ChainRunner`, the exhaustive
  `TestStore`, `WorkerTester`, the deterministic-async toolkit's Kotlin half,
  and the kernel-trace apparatus. Platform finding, encoded in `settleUntil`:
  coroutine-test's `advanceUntilIdle` is FOREGROUND-filtered — background-scope
  work (workers, shell observations) drains via `runCurrent`/`yield`, and
  virtual time stays an explicit act (`advanceTimeBy`).
- **`dev.modaal.duet:shells-compose`** — the shell half's twins (the
  mirror rule), headless by design (no Compose dependency). Config-change
  stance: hosts live in the RETAINED/logical scope —
  InstanceKeeper as substrate, not API (test-scope dependency only; the
  RetainedScopeTest receipt confirms rotation never crosses the worker
  bracket).
- **Kernel-trace fixtures, both flavors — kernel contract v1 FROZEN**: the
  KMP kernel replays all six committed Swift-recorded traces BYTE-IDENTICALLY
  under coroutine virtual time (repeat-stable; negative control trips). The
  Swift recorder stays the writer of record. Lockstep is structural on Kotlin
  (Flow `emit` reduces synchronously in the collector); the log needs no lock
  (single-threaded virtual scheduler).
- **The replay protocol formalized as v1** (`contracts/replay-protocol-v1.md`)
  — the versioned flavor seam: JSON-lines stdio, ONE `reduce` op (trees in,
  canonical strings out), chains via CLI-side per-node state slots, `record`/
  `--check` through the CLI-side §6 writer. Both servers stamp v1; a
  conforming runner is the flavor's whole obligation.
- **The SKIE packaging receipt** (`kotlin/consumer-receipt/` +
  `kotlin/scripts/xcframework-receipt.sh`): the app-shaped framework (kernel +
  a commonMain receipt feature) built via SKIE, with a Swift consumer
  replaying the committed kotlin-corpus fixtures across the boundary.

#### Twin thinness record

| Twin | LOC (K) | Thinness vs the Swift realization |
| --- | --- | --- |
| `StoreHost` + `Working`/`adopt` | ~110 | same duties; scope-parameterized (coroutine structured concurrency replaces ambient `Task`); `adoptTeardown` named (SAM ambiguity) |
| `ChildStores`/`ChildSlot` | ~90 | duty-identical port; main-confined by contract instead of `@MainActor` |
| `ProjectionJoin`/`StateTransitions` | ~110 | duties identical; collection rides the host scope — a reduce is observed within the same main-loop turn, not before `send` returns (StateFlow conflation coalesces intermediates; value-driven appliers make both safe) |
| `Relay` | ~15 | verbatim twin |
| `PresentationRegistry` | ~50 | generic over `Surface` where Swift pins `AnyView` (no erasure type needed; keeps the artifact Compose-free); sealed-leaf → root-registration resolution via `isInstance` |
| Handles (`Activatable`, `StoreChild`, `ViewShellChild`) | ~45 | carry ONLY the activate/teardown ordering contract — Compose composition lifetimes absorb the view half |
| `KernelClock` | ~15 | the seam alone: coroutine virtual time IS the test realization (no `TestClock` type) |
| `WorkerTester` | ~60 | same guarantees; no lock (virtual scheduler), no main-loop-pumping caveats |
| `untilCancelled` | 1 | `awaitCancellation` — the platform provides the park |

### Changed

- **The manifest moved to the repo root** (`Package.swift`; sources stay under
  `swift/`, targets carry explicit `path:`s). SwiftPM resolves `.package(url:)`
  dependencies against the repository root only, so this is the URL-consumable
  public shape — `.package(url: "…/duet.git", from: …)` now works once the repo
  is published. One URL-resolvable package per repo: the CombineRIBs coexistence
  helpers live in their own repo (`duet-migration`) so this package's dependency
  graph stays RIBs-free for every consumer.

### Added

- **The deterministic-async toolkit v1** — the corpus's
  flake-class fixes productized in `DuetTesting`: `settleUntil` /
  `settle(byResending:until:)` (turn control + the re-send-until-projected
  pattern, class B), `ChildDeallocLedger` (the churn-ledger weak-tracking
  assertion, first-class), `SuiteWallClockBudget` (the degraded-host signature
  as an opt-in diagnostic — never a bound-widening prompt), and
  `SuitePollingDefaults` (the suite-wide bounds as values, assertion-library
  agnostic). Virtual time (`TestClock`) predates the slice.

- **Kernel-trace fixtures, v0** (Swift side): the
  contract-observable runtime rules recorded as replayable canonical traces
  under virtual time — `KernelTraceRecorder`/`KernelTraceEvent` (`DuetTesting`)
  plus six rule fixtures (`swift/Tests/parity/fixtures/kernel-trace/`:
  send-reduce-sync, effect-start-order, effect-roundtrip, cancel-in-flight,
  teardown-cancels, reentrancy-queue) with a byte gate (REGEN_FIXTURES=1 to
  re-record). Design contract: [contracts/kernel-trace-v0.md](contracts/kernel-trace-v0.md)
  — lockstep delivery (delivery order IS reduce order) and
  one-ending-per-window (cross-effect ending order is contract-undefined);
  the Kotlin kernel reproduces the traces, then kernel contract v1
  freezes.

- **The node-lifecycle piece** — what retires the six
  RIBs symbols: `Activatable` (the handles' main-actor lifecycle surface,
  replacing the erased `Interactable`) and `ViewShell` (an `isActive` latch,
  `bind()`/`unbind()` hooks, and an owned `StoreHost` that unwinds at
  `deactivate()` — replaces `PresentableInteractor`/`Interactor`/`Presentable`;
  presenter references become plain properties). Decision of record: a CLASS,
  not a protocol-with-default-implementation — the latch and host are stored
  state. The generic handle vocabulary moves framework-side with it:
  `StoreChild` (owned store: `teardown()` = shell down, then store) and
  `ViewShellChild` (hoisted store: activate/deactivate only), UIKit-gated
  (`#if canImport(UIKit)` — receipts live in the consuming app's churn specs;
  the macOS host lane carries the `ViewShell` latch/ordering receipts).

- **The worker seam** — lifecycle-bound stateful processing (the RIBs Worker
  role, re-substrated on structured concurrency): the freestanding `Working`
  protocol (`run() async` is the worker's whole life; cancellation IS stop)
  with the `untilCancelled()` park for subscription-shaped machinery
  (`DuetShells`); `StoreHost.adopt(_ worker:)` — registration starts `run()`
  in registration order, `teardownAll()` cancels LIFO with everything else
  adopted, and the `liveWorkerCount` ledger makes the leak class observable;
  `WorkerTester` (`DuetTesting`) — the logical-test bracket whose `finish()`
  fails on a worker still running after cancellation, wall-clock-free by
  construction. Workers feed features only through the existing seams
  (environment streams / relayed actions); no fixture lane — workers carry
  logical tests only.

- **`swift/` — the Swift flavor as an SPM package**, all targets in Swift 6 language
  mode (strict concurrency complete) from birth:
  - **`Duet`** — the kernel: the `Store` runtime (synchronous reduce, queued
    reentrancy, teardown-cancels-everything), `Effect` as equatable data with
    cancel-in-flight identity, the `KernelClock` seam, and the `CanonicalSumCodable`
    marker protocol.
  - **`DuetShells`** — the app-agnostic composition glue: `StoreHost`,
    `ChildStores`/`ChildSlot` reconcilers, `ProjectionJoin`/`StateTransitions`,
    `Relay`, `PresentationRegistry`, the audited `kernelStream()` Combine bridge
    (now explicitly `Output: Sendable`), and the route-spine carrier
    (`RouteSpineCodec` + `RestoredSpineBox`), made generic over the app's spine type.
  - **`DuetReplay`** — the replay-protocol half, XCTest-free: the compact canonical
    writer/decoder, the typed `ReplayFeature` registry entry, and the JSON-lines
    `ReplayServer` (protocol v0) an app's replay-runner executable wraps in three lines.
  - **`DuetTesting`** — the in-process test support: the scenario DSL (feature +
    chain dialects, `Branch` expansion), record/verify runners, fixture replay with
    first-divergence reporting, run reports, `TestClock` virtual time, and the
    exhaustive `TestStore`. Fixture-directory resolution now always walks up from the
    CONSUMER's source paths, so the library works from a dependency checkout.
- **`contracts/`** — the three normative contracts (store kernel, canonical
  serialization, presentation), versioned with the code; module names updated to the
  Duet targets and internal references made self-contained.
- **Framework test suites** (44 tests) with their own fixture corpus under
  `swift/Tests/parity/fixtures/`, governed by the same corpus rules as a consuming
  repo: kernel runtime + TestStore receipts, shell-glue receipts (the join,
  reverse-order teardown, bridge cancellation), reconciler and spine receipts,
  scenario/chain DSL end-to-end (recorded fixtures + `linkToNext`), pretty-writer
  byte-stability, the formatter golden, replay-protocol receipts, and canonical
  scalar-rule receipts.

## [0.0.1] — 2026-07-22

Identity release. No published artifacts — this release fixes who the project is, under what terms, and what lands next.

### Added

- **Name and identifiers.** The framework is **Duet**: repository `github.com/modaal-agent/duet`; SPM products `Duet` / `DuetShells` / `DuetTesting`; Maven coordinates `dev.modaal.duet:kernel` / `:kernel-test` / `:shells-compose`; CLI `duet`; MCP tool namespace `duet_*`.
- **License.** MIT ([LICENSE](LICENSE)), copyright Modaal.dev. Contributions are inbound = outbound MIT; no CLA.
- **Contribution policy.** The conformance corpus is the contribution gate — corpus byte-green on every touched lane, re-record with the fixture diff as the review artifact, lockstep rule across the two core flavors ([CONTRIBUTING.md](CONTRIBUTING.md)).
- **Public identity and roadmap.** What Duet is, the core/flavor model, the open boundary (the repo is self-sufficient; no upsell stubs), and the extraction roadmap ([README.md](README.md)).
