# Tooling by stack

How the rules in [SKILL.md](../SKILL.md) map to common tools. Use the project's own tools when they differ. For a stack not listed here, find the same four things before writing tests:

- where the coverage threshold is set, and how to make it cover branches
- how to exclude a file, and how to exclude a block with a reason on the same line
- where integration tests live, and how the coverage run leaves them out
- the project's mechanism for injecting dependencies and typing test doubles

## Coverage thresholds and exclusions

| Stack | Threshold at 100 | Exclude a file | Exclude a block, with its reason |
|-------|------------------|----------------|----------------------------------|
| Python (coverage.py, pytest-cov) | `[tool.coverage.report] fail_under = 100`, with `branch = true` under `[tool.coverage.run]` | `omit` under `[tool.coverage.run]` | `# pragma: no cover - entry point`, or `# pragma: no branch - <reason>` |
| TypeScript/JavaScript (Jest) | `coverageThreshold.global`: `lines`, `branches`, `functions`, `statements` at 100 | `"!path"` in `collectCoverageFrom`, or `coveragePathIgnorePatterns` | `/* istanbul ignore next -- <reason> */`; with the v8 provider, `/* v8 ignore next -- <reason> */` |
| TypeScript/JavaScript (Vitest) | `test.coverage.thresholds`: `lines`, `branches`, `functions`, `statements` at 100 | `test.coverage.exclude` | `/* v8 ignore next -- @preserve <reason> */` (`@preserve` stops esbuild stripping it) |
| Go | `go test -coverprofile` has no threshold. Use [go-test-coverage](https://github.com/vladopajic/go-test-coverage) with `threshold: { file: 100, package: 100, total: 100 }` in `.testcoverage.yml` | `exclude.paths` in `.testcoverage.yml` | `// coverage-ignore - <reason>` on the block's opening line. Go measures statements, not branches |
| Rust ([cargo-llvm-cov](https://github.com/taiki-e/cargo-llvm-cov)) | `--fail-under-lines 100` in CI; add `--branch` on nightly | `--ignore-filename-regex` | `#[cfg_attr(coverage_nightly, coverage(off))] // <reason>` |
| Java/Kotlin (JaCoCo) | `jacocoTestCoverageVerification` rules with `LINE` and `BRANCH` counters at `minimum = 1.0` | `classDirectories` excludes | None built in. JaCoCo skips code annotated `@Generated`, which belongs only on generated code. Exclude the file and give the reason in a comment |
| Kotlin (Kover) | `kover { reports { verify { rule { minBound(100) } } } }` | `filters { excludes { classes(...) } }` | A project annotation such as `@ExcludeFromCoverage(reason = "...")` registered with `annotatedBy` |
| C# (coverlet) | `<Threshold>100</Threshold>` with `<ThresholdType>line,branch</ThresholdType>` | `<ExcludeByFile>` | `[ExcludeFromCodeCoverage(Justification = "<reason>")]` |
| Ruby (SimpleCov) | `enable_coverage :branch` and `minimum_coverage line: 100, branch: 100` | `add_filter` | `# :nocov: <reason>` on the opening marker |

Tools without line coverage, such as Terraform, still follow the other rules. Mock providers and data sources (`mock_provider` in `terraform test`), and use fake values.

## Doubles and integration tests

| Stack | Interface to type doubles against | Integration tier |
|-------|-----------------------------------|------------------|
| Python | `Protocol`, or the real class with a fake subclass | `tests/integration/`, left out of the coverage run |
| TypeScript/JavaScript | An exported interface or type, with `satisfies` on the double | An `integration` Jest project or Vitest workspace, left out of coverage |
| Go | A small interface declared where it's used | A `//go:build integration` tag, or its own package |
| Rust | A trait, passed as a generic or `dyn` | The crate's `tests/` directory, which is Rust's own integration tier |
| Java/Kotlin | An interface, implemented by a hand-written fake | A separate `integrationTest` source set, or Maven Failsafe |
| C# | An interface, implemented by a hand-written fake | A separate `*.IntegrationTests` project |
| Ruby | A duck-typed fake, checked with `instance_double` or `verify_partial_doubles` | `spec/integration/`, filtered out of the coverage run |

Mocking libraries (unittest.mock, Jest, gomock, mockall, Mockito, Moq, RSpec mocks) are fine for spies. Prefer a hand-written fake for anything with state.

## Hook coverage

The hook requires a reason after these inline exclusions:

- `istanbul`, `c8`, and `v8` ignore comments
- `# pragma: no cover` and `# pragma: no branch`
- `// coverage-ignore`
- `coverage(off)` attributes
- `[ExcludeFromCodeCoverage]` with no `Justification`

It flags a lower or removed threshold in:

- the config files in the first table: `pyproject.toml`, `setup.cfg`, `.coveragerc`, `package.json`, `jest.config.*`, `vitest.config.*`, `.testcoverage.yml`, `build.gradle(.kts)`, `pom.xml`, `*.csproj`, `Directory.Build.props`, `.simplecov`, and `codecov.yml`
- CI files that pass thresholds as flags, such as `.github/workflows/*.yml`, `.gitlab-ci.yml`, and `Makefile`
