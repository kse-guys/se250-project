# ADR 001 — MVVM with Combine, not MVP or MVC

- Status: **Proposed.** Written by Member 1 on 2026-12-12; the team ratifies it at kickoff.
- Deciders: Alla (Member 1), with the team's roadmap as input

## Context

The course lets us pick MVC, MVP or MVVM. The rubric gives 8 points each to:

- Architecture: modular, reusable and testable
- Memory/concurrency: weak references and Combine or GCD
- Tests: ≥ 50% coverage; we aim for 65%

We have four people, two days, UIKit only and three screens. All three screens show the same data and must refresh when it changes. Four people will be editing the project at once, so we want few merge conflicts.

## Decision

Use **MVVM with Combine bindings**:

- **ViewModels** take services through `init`, expose state with `@Published` and take user actions as plain methods. They import `Foundation` and `Combine` only, never UIKit.
- **ViewControllers** subscribe with `sink { [weak self] … }` or `assign(to: &$property)`, store `AnyCancellable`s, render state and forward user actions. They hold no business logic.
- **Banned:** `assign(to:on: self)`. It keeps a strong reference to `self` that `[weak self]` cannot break, so the screen leaks. This is a code review check.
- **Services** such as `MoodRepository` sit behind protocols and are injected, so tests swap in mocks.

## Alternatives considered

### MVP

A presenter drives a passive `View` protocol that the view controller implements.

- **For:** just as testable as MVVM. The presenter is plain Swift, and tests check calls on a mock view.
- **Against:**
  - Each screen needs a view protocol, a presenter and a mock view: three types where MVVM needs one view model. Over three screens and two days that adds up.
  - The presenter *pushes* each change into the view (`view.showEntries(…)`, `view.setSaveEnabled(…)`). Our data arrives as a Combine stream from the repository, so the presenter would subscribe to it and then forward every change by hand. MVVM exposes the stream as state, and the view subscribes directly.
  - The rubric names Combine. In MVVM, Combine is the binding mechanism itself, so we can show it on every screen. In MVP it would only appear inside presenters.
  - Testing a presenter means checking the order of calls on a mock view. Testing a view model means checking published values. The second is easier to read and less brittle.

### MVC

The view controller owns the logic and talks to the model directly.

- **For:** the least code, and the UIKit default.
- **Against:**
  - Logic ends up in `UIViewController` subclasses ("massive view controller"). The rubric's 4-point band is "tightly coupled components or poor separation of concerns", which is what that looks like.
  - Testing a view controller means loading its view and driving UIKit. Most of our 65% coverage would then have to come from slow, flaky UI tests instead of fast unit tests.
  - Nothing keeps four people's code consistent; each screen would drift into its own structure.

## Consequences

**Good**

- View models and services are pure Swift, so most coverage comes from fast unit tests with `MockMoodRepository`.
- One shared publisher refreshes all three screens with no notification plumbing.
- A rule anyone can check in review: *only View files import UIKit.*
- Each member owns a vertical slice (view, view model, tests), which keeps merges small.

**Bad / costs**

- Combine has a learning curve (`[weak self]`, cancellables, `receive(on:)`). We address it with one shared binding pattern in the first screen that others copy.
- Bindings can retain cycles if `[weak self]` is forgotten. The leak check (Member 1) and `deinit` logging catch this.
- Navigation has no home in MVVM. A view controller pushes the next screen itself, or we add an optional coordinator (Member 4's choice).

## How we will check it

- Code review: no `import UIKit` in `ViewModels/`, `Services/` or `Model/`.
- Every view model has a unit test file that uses a mock repository.
- A unit test per view model: subscribe it to a repository, release it, and check that a weak reference to it is `nil` (automated proof of deallocation).
- `deinit` logs fire for pushed and presented screens, such as the edit flow. Tab-root controllers live as long as the app, so they are not expected to deinit.
