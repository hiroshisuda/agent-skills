---
name: writing-tests
description: Use when writing, changing, or reviewing tests, test data, test doubles, or coverage config in any language, when adding code that needs tests, or when a coverage check fails.
---

# Writing tests

These rules hold in every language and test framework. [references/tooling.md](references/tooling.md) maps them to the tools of common stacks, such as each one's coverage threshold setting and exclusion syntax. For a stack it doesn't list, find the project's equivalent of each, and follow the project's existing tools over the examples there.

## Two tiers

- **Unit tests** check only the code we wrote. They replace every external dependency with a test double, and they alone must reach the coverage bar.
- **Integration tests** check wiring and contracts against real infrastructure, such as a database, a cloud emulator, or a fixture server. Keep them few. Their coverage counts only for adapters.
- **Adapters** are the thin modules that do the I/O behind an interface, such as the SQL behind a repository or the HTTP calls behind a provider client. They don't make decisions. The integration tier covers them, and unit tests cover everything above them through fakes of their interfaces.

Keep the tiers in separate directories, and point the coverage run at the unit tests only. In a project that mixes them, move a test to its tier when you touch it.

## Unit tests check only our code

- A unit test covers one unit. Replace everything outside it with a test double: network, database, filesystem, clock, randomness, environment, SDKs, and other modules' I/O.
- Test what our code does with a dependency: which calls it makes and how it handles each result, errors and empty responses included. Don't test that the dependency works, such as a query library caching or an ORM writing rows.
- Test through the unit's public interface, not its private helpers.

## Inject dependencies

- Code takes its dependencies as parameters, constructor arguments, or context, and the test passes in doubles. If code can only be tested by patching a module or a global, refactor it to take the dependency. Don't patch.
- Patching is only for platform or native modules that can't be injected, and belongs in shared test setup, not in each test.
- Use fakes, such as an in-memory repository or a settable clock, for dependencies with state. Use mocks or spies to check the calls our code makes.
- Type every double against the real interface or trait. A contract change then fails the type check or the build. Don't widen types or cast to make a double fit.
- Keep shared doubles in one place per project and reuse them.

## Coverage

- Unit tests cover 100% of lines and branches. Set the coverage tool's thresholds to 100 so CI fails below it. Where a tool can't measure branches, hold lines at 100.
- Exclude only code that does nothing but set up a dependency. That covers framework entry points, generated code, type-only declarations, provider or client setup, and the composition root that wires services. Never exclude logic, branches, or error handling.
- Exclude the adapter directory from unit coverage by path too, with the reason beside it. A second coverage run, over the integration tier, must cover 100% of the adapters.
- Move any decision out of setup and adapter code, such as picking a config value, a retry policy, or how to map a row, into a function the unit tests cover.
- Make each exclusion explicit and give its reason:
  - a whole file: a path in the coverage config with a comment giving the reason. If the format has no comments, give it in the project's testing doc
  - a block or line: the language's inline exclusion, with the reason on the same line
- Never lower a threshold or add an exclusion to make a check pass. Write the test, or ask the user.
- Every test asserts behavior, whatever the coverage number says. A test that runs lines without checking a result doesn't count.

## Test data

- No real data. Don't copy production payloads, real names, emails, user or device IDs, tokens, or recorded files into tests. Use values that are plainly fake, such as `user-1` or `rider@example.test`.
- Build data with one hand-written, typed factory per model, with fixed, valid defaults and overrides: `make_workout(duration_min=0)`. Keep factories next to the shared doubles.
- A test sets only the fields its assertion depends on. Everything else comes from the factory's defaults.
- Work out expected values from the inputs: `assert total == a.km + b.km`.
- When a model changes, update its factory once. A test changes only when the logic or the contract it checks changes. If one change breaks many unrelated tests, fix how they build their data.
- Inject the clock, time zone, ID generator, and random seed so every run gives the same result.
- Don't snapshot large or changing output. Assert the fields that matter.

## Test structure

- Arrange, act, assert. One behavior per test, and the name states it: `returns no sessions when the plan is empty`.
- Cover the error and edge paths as well as the happy path: empty, missing, invalid, boundary, and each error the dependency can return.
- Tests are independent: no shared mutable state and no dependence on order.

## Hook

After each write, a hook flags inline coverage exclusions with no reason after them, and edits to coverage config that lower or remove a threshold. It also notes each new path exclusion so you can confirm it's setup code only. Fix every finding, and mention new exclusions in your summary. [references/tooling.md](references/tooling.md) lists what it recognizes.
