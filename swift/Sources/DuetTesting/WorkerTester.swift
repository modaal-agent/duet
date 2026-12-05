// Copyright (c) 2026 Modaal.dev
// Licensed under the MIT License. See LICENSE file for details.

import Duet
import DuetShells
import Foundation
import XCTest

/// The worker seam's test bracket: instantiate the worker with fakes
/// (mutation gateways, virtual-time clocks), `start()` it, drive the fakes,
/// assert emitted stream values / recorded imperative calls, then `finish()`.
///
/// Workers carry logical tests only — behavioral assertions through this
/// harness, never fixtures; parity is never gated at the worker. The leak
/// guarantee is the harness's, not a convention's: a worker whose `run()` has
/// not returned after cancellation fails the test at `finish()`.
///
/// Deliberately nonisolated (state under a lock): callable from async XCTest
/// methods AND from synchronous spec DSLs (Quick `it` closures — the legacy
/// suites the worker sweep converts). Polling consumers pair `cancel()` with
/// an eventually-true `isFinished`; async consumers use `finish()`, which
/// suspends until `run()` returns. A worker that settles is never raced
/// against a clock: the timeout only decides when a worker that does not
/// settle fails the test. `start()` launches `run()` on the global executor;
/// anything the worker delivers to the main thread still needs the
/// consumer's usual main-loop pumping (Nimble's `toEventually`, or yields).
public final class WorkerTester<W: Working>: @unchecked Sendable {
  public let worker: W

  private let lock = NSLock()
  private var task: Task<Void, Never>?
  private var completed = false
  private var waiters: [SettleWaiter] = []

  public init(_ worker: W) {
    self.worker = worker
  }

  /// Starts `run()` in a dedicated task — the `StoreHost.adopt` bracket,
  /// test-side.
  public func start() {
    lock.lock()
    precondition(task == nil, "start() called twice — one bracket per tester")
    task = Task { [worker] in
      await worker.run()
      self.markCompleted()
    }
    lock.unlock()
  }

  /// Cancels the worker's task without waiting. Poll `isFinished` to
  /// eventually-assert settling from synchronous harnesses.
  public func cancel() {
    lock.lock()
    let task = task
    lock.unlock()
    task?.cancel()
  }

  /// Whether `run()` has returned. Never started counts as finished (nothing
  /// is running).
  public var isFinished: Bool {
    lock.lock()
    defer { lock.unlock() }
    return task == nil || completed
  }

  /// Cancels the worker's task and suspends until `run()` returns or
  /// `timeoutNanoseconds` pass on `clock`, whichever comes first. Returns
  /// whether the worker settled.
  ///
  /// The worker's teardown runs on the global executor and on whatever actor
  /// its `run()` hops to, so no count of the caller's own yields bounds how
  /// long it takes. The default bound, five seconds on `LiveClock`, is a
  /// failure bound only: a worker that settles returns as soon as `run()`
  /// does. Pass a `TestClock` to reach the bound in virtual time.
  @discardableResult
  public func cancelAndSettle(
    timeoutNanoseconds: UInt64 = 5_000_000_000,
    clock: any KernelClock = LiveClock()
  ) async -> Bool {
    cancel()
    let waiter = SettleWaiter()
    if !register(waiter) {
      return true
    }

    // The timer child resolves the waiter with `false` when the bound passes;
    // `markCompleted()` resolves it with `true` first when `run()` returns.
    // The group never waits on the worker's task itself, so a worker that
    // never returns cannot hold the group open.
    return await withTaskGroup(of: Void.self, returning: Bool.self) { group in
      group.addTask {
        try? await clock.sleep(nanoseconds: timeoutNanoseconds)
        waiter.resolve(false)
      }
      let settled = await waiter.value()
      group.cancelAll()
      return settled
    }
  }

  /// Cancels the worker's task and yields until `run()` returns, at most
  /// `maxYields` times. Returns whether the worker settled.
  @available(
    *, deprecated,
    message: """
      A count of yields bounds no time: the worker's teardown runs on other executors. \
      Use cancelAndSettle(timeoutNanoseconds:clock:).
      """
  )
  @discardableResult
  public func cancelAndSettle(maxYields: Int) async -> Bool {
    cancel()
    var budget = maxYields
    while !isFinished && budget > 0 {
      await Task.yield()
      budget -= 1
    }
    return isFinished
  }

  /// The exhaustivity analog for workers: cancels, waits for `run()` to
  /// return, and FAILS if it has not returned within `timeoutNanoseconds` on
  /// `clock` — the leak class that stop-by-convention could not catch, made a
  /// harness guarantee. A worker that never returns fails the test at the
  /// bound; it does not hang it.
  public func finish(
    timeoutNanoseconds: UInt64 = 5_000_000_000,
    clock: any KernelClock = LiveClock(),
    file: StaticString = #filePath, line: UInt = #line
  ) async {
    let settled = await cancelAndSettle(timeoutNanoseconds: timeoutNanoseconds, clock: clock)
    if !settled {
      failStillRunning(file: file, line: line)
    }
  }

  /// `finish()` bounded by a count of yields.
  @available(
    *, deprecated,
    message: """
      A count of yields bounds no time: the worker's teardown runs on other executors. \
      Use finish(timeoutNanoseconds:clock:).
      """
  )
  public func finish(maxYields: Int, file: StaticString = #filePath, line: UInt = #line) async {
    cancel()
    var budget = maxYields
    while !isFinished && budget > 0 {
      await Task.yield()
      budget -= 1
    }
    if !isFinished {
      failStillRunning(file: file, line: line)
    }
  }

  private func failStillRunning(file: StaticString, line: UInt) {
    XCTFail(
      """
      \(type(of: worker)) is still running after cancellation — run() must \
      return promptly once its task is cancelled (park on untilCancelled(), \
      or check Task.isCancelled in loops)
      """,
      file: file, line: line)
  }

  /// The locked slice of `cancelAndSettle`, synchronous so the lock never
  /// spans a suspension. Returns false when `run()` has already returned or
  /// never started, and there is nothing to wait for.
  private func register(_ waiter: SettleWaiter) -> Bool {
    lock.lock()
    defer { lock.unlock() }
    if task == nil || completed {
      return false
    }
    waiters.append(waiter)
    return true
  }

  private func markCompleted() {
    lock.lock()
    completed = true
    let waiters = self.waiters
    self.waiters = []
    lock.unlock()
    for waiter in waiters {
      waiter.resolve(true)
    }
  }
}

/// One `cancelAndSettle` call's outcome: resolved once, by whichever of
/// `run()` returning and the timeout comes first; later resolutions are
/// ignored.
private final class SettleWaiter: @unchecked Sendable {
  private let lock = NSLock()
  private var outcome: Bool?
  private var continuation: CheckedContinuation<Bool, Never>?

  func resolve(_ settled: Bool) {
    lock.lock()
    guard outcome == nil else {
      lock.unlock()
      return
    }
    outcome = settled
    let continuation = self.continuation
    self.continuation = nil
    lock.unlock()
    continuation?.resume(returning: settled)
  }

  func value() async -> Bool {
    await withCheckedContinuation { (continuation: CheckedContinuation<Bool, Never>) in
      park(continuation)
    }
  }

  private func park(_ continuation: CheckedContinuation<Bool, Never>) {
    lock.lock()
    if let outcome {
      lock.unlock()
      continuation.resume(returning: outcome)
      return
    }
    self.continuation = continuation
    lock.unlock()
  }
}
