// Copyright (c) 2026 Modaal.dev
// Licensed under the MIT License. See LICENSE file for details.

import Combine
import Duet
import DuetShells
import DuetTesting
import Foundation
import XCTest

/// WorkerTester receipts: the bracket (start → drive fakes → assert →
/// finish), and the exhaustivity analog — a worker whose `run()` survives
/// cancellation is reported as a failure, never a hang.
@MainActor
final class WorkerTesterTests: XCTestCase {

  func testBracketDrivesAWorkerThroughItsFakes() async {
    let source = PassthroughSubject<Int, Never>()
    let worker = DoublingWorker(source: source)
    let tester = WorkerTester(worker)

    tester.start()
    await settle()
    source.send(2)
    source.send(21)
    XCTAssertEqual(worker.doubled, [4, 42])

    await tester.finish()
  }

  func testATeardownThatHopsAcrossExecutorsSettles() async {
    // After cancellation, run() awaits an actor and then the main actor
    // before it returns. finish() waits for that whole teardown, however
    // many turns the other executors take.
    let worker = HoppingWorker()
    let tester = WorkerTester(worker)
    tester.start()
    await settle()

    let settled = await tester.cancelAndSettle()
    XCTAssertTrue(settled)
    XCTAssertEqual(worker.teardownSteps, ["actor", "main actor"])
  }

  func testAHungWorkerFailsAtTheTimeoutInsteadOfHanging() async {
    // The bound runs on a TestClock: the worker never returns, and the test
    // reaches the timeout by advancing virtual time.
    let clock = SleepCountingClock()
    let tester = WorkerTester(HungWorker())
    tester.start()
    await settle()

    let outcome = Outcome()
    let waiting = Task {
      outcome.set(await tester.cancelAndSettle(timeoutNanoseconds: 5_000_000_000, clock: clock))
    }
    while clock.sleepsStarted == 0 {
      await Task.yield()
    }
    await clock.testClock.advance(byNanoseconds: 4_999_999_999)
    XCTAssertNil(outcome.value, "settling waits until the timeout passes")

    await clock.testClock.advance(byNanoseconds: 1)
    await waiting.value
    XCTAssertEqual(
      outcome.value, false, "a run() that ignores cancellation must be reported, not awaited forever")
  }

  func testFinishWithoutStartIsTriviallySettled() async {
    let tester = WorkerTester(DoublingWorker(source: PassthroughSubject()))
    let settled = await tester.cancelAndSettle()
    XCTAssertTrue(settled)
  }

  func testSynchronousSurfaceServesPollingHarnesses() async {
    // The Quick-spec shape: sync start/cancel + eventually-true isFinished
    // (here settled with yields; Nimble consumers poll with toEventually).
    let tester = WorkerTester(DoublingWorker(source: PassthroughSubject()))
    tester.start()
    XCTAssertFalse(tester.isFinished)
    await settle()

    tester.cancel()
    var budget = 10_000
    while !tester.isFinished && budget > 0 {
      await Task.yield()
      budget -= 1
    }
    XCTAssertTrue(tester.isFinished)
  }
}

// MARK: - Fixtures

/// Subscription-shaped worker under test: consumes a fake source, records
/// its transform — the logical-test surface WorkerTester brackets.
@MainActor
private final class DoublingWorker: Working {
  private let source: PassthroughSubject<Int, Never>
  private(set) var doubled: [Int] = []

  init(source: PassthroughSubject<Int, Never>) {
    self.source = source
  }

  func run() async {
    var bag = Set<AnyCancellable>()
    source
      .sink { [weak self] value in self?.doubled.append(value * 2) }
      .store(in: &bag)
    await untilCancelled()
    bag.removeAll()
  }
}

/// The leak exemplar: parks on a continuation nothing ever resumes, so
/// cancellation never reaches it.
private final class HungWorker: Working {
  func run() async {
    await withCheckedContinuation { (_: CheckedContinuation<Void, Never>) in }
  }
}

/// A worker whose teardown after cancellation takes two hops: a call into an
/// actor, then a hop to the main actor. It records each step it finishes.
private final class HoppingWorker: Working, @unchecked Sendable {
  private let lock = NSLock()
  private var steps: [String] = []
  private let ledger = TeardownLedger()

  var teardownSteps: [String] {
    lock.lock()
    defer { lock.unlock() }
    return steps
  }

  func run() async {
    await untilCancelled()
    await ledger.close()
    record("actor")
    await MainActor.run {}
    record("main actor")
  }

  private func record(_ step: String) {
    lock.lock()
    steps.append(step)
    lock.unlock()
  }
}

private actor TeardownLedger {
  private(set) var closed = false

  func close() {
    closed = true
  }
}

/// `TestClock`, plus a count of the sleeps begun on it, so a test advances
/// time only once the settle timer waits on the clock.
private final class SleepCountingClock: KernelClock, @unchecked Sendable {
  let testClock = TestClock()
  private let lock = NSLock()
  private var started = 0

  var sleepsStarted: Int {
    lock.lock()
    defer { lock.unlock() }
    return started
  }

  func sleep(nanoseconds: UInt64) async throws {
    noteSleep()
    try await testClock.sleep(nanoseconds: nanoseconds)
  }

  private func noteSleep() {
    lock.lock()
    started += 1
    lock.unlock()
  }
}

/// A value one task sets and the test reads.
private final class Outcome: @unchecked Sendable {
  private let lock = NSLock()
  private var stored: Bool?

  var value: Bool? {
    lock.lock()
    defer { lock.unlock() }
    return stored
  }

  func set(_ value: Bool) {
    lock.lock()
    stored = value
    lock.unlock()
  }
}

private func settle(_ turns: Int = 20) async {
  for _ in 0..<turns {
    await Task.yield()
  }
}
