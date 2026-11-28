# Verification — morph_route

`tool/harness/verify <fast|normal|full>` is the only thing that decides whether this
repo's changes pass. An agent's judgement is not verification; the exit code and the
`verify.json` it writes are.

The checks below are this repository's actual commands — the same ones
`.github/workflows/ci.yml` runs on every PR. See `AGENTS.md` for where each one came from.

## Tiers

| Check | Command | fast | normal | full |
|---|---|:--:|:--:|:--:|
| `format` | `dart format --output=none --set-exit-if-changed .` | ✓ | ✓ | ✓ |
| `analyze` | `flutter analyze` | ✓ | ✓ | ✓ |
| `test` | `flutter test` | | ✓ | ✓ |
| `example_analyze` | `flutter analyze` in `example/` | | ✓ | ✓ |
| `publish_dry_run` | `flutter pub publish --dry-run` | | | ✓ |

- **fast** — static only, a couple of seconds. The working loop.
- **normal** — adds execution and the demo app. The default for any change under `lib/`.
- **full** — adds the pub.dev release gate. Required for `pubspec.yaml`,
  `CHANGELOG.md`, and `lib/morph_route.dart` (the public export barrel).

Which tier a change *requires* is not a matter of opinion: `risk.rules` in
`.claude/harness/config.json` maps the changed-file set to a tier, and the completion gate
takes the highest of (the task's declared tier, the classifier's tier, the tier the verify
run itself recorded). Declaring `fast` on a change to `pubspec.yaml` does not make it a fast
change. A change under `test/` requires `normal`, so it always runs `flutter test`.

## Check selection (`inputs`)

Each check declares the paths it reads (`verification.checks.<name>.inputs`). Inside the
required tier, a verify runs only the checks whose inputs the change touches; the rest are
recorded `not_applicable`. A tracked path no check declares runs every check of the tier.

| Check | Reads |
|---|---|
| `format`, `analyze` | every `*.dart` file (root `flutter analyze` also covers `example/`), both `analysis_options.yaml`, both `pubspec.yaml` |
| `test` | `pubspec.yaml`, `lib/**`, `test/**`, `dart_test.yaml` |
| `example_analyze` | `pubspec.yaml`, `example/**`, `lib/**` (the example depends on the package by path) |
| `publish_dry_run` | what ships per `.pubignore`: `pubspec.yaml`, `lib/**`, `test/**`, `example/{lib,test}/**`, `example/pubspec.yaml`, `example/analysis_options.yaml`, `example/README.md`, `README.md`, `CHANGELOG.md`, `LICENSE`, `analysis_options.yaml`, `.pubignore`, both `.gitignore` |

- `example/ios/**` and `example/android/**` are mapped to `example_analyze` so they stay live,
  but no local check builds them: a native-shell change in `fast` runs nothing locally and is
  covered by the CI `ios-e2e` job.
- `demo.gif` / `demo.mov` are `verification.inert_paths` (excluded by `.pubignore`, read by
  nothing). `CHANGELOG.md` and `LICENSE` are inputs of `publish_dry_run` (pub validates them),
  so they are live, not inert.
- `tool/harness/**` and `.claude/harness-version` are `global_inputs`: changing the verifier
  runs every check. `.claude/harness/config.json` is always global.

Add a path to the right check's `inputs` whenever a check starts reading it; an undeclared
input is a missed break. `harness repo doctor --repo .` lists tracked paths no check covers.

## CI evidence

`verification.ci` declares the `ci.yml` job "format · analyze · test · publish dry-run"
(job display name, which is what GitHub reports) as covering all five checks and the `full`
tier: it runs the same commands with the same scope. A green run of that job on the exact
pushed head completes the task without a local run. CI never counts when the change touches
`.github/workflows/**` or harness policy (this config, `tool/harness/**`).

## Known state of this repo (2026-09-21, at bootstrap)

Recorded here because a check that is green for the wrong reason is worse than a red one:

- **`format` is clean** at 120 columns (`formatter.page_width` in `analysis_options.yaml`
  and `example/analysis_options.yaml`), matching how the source was written.
- **`test`** runs the widget tests under `test/` (mirroring `lib/src/`). If that
  directory were ever empty the verifier would report `test` as **`skipped`** and
  `normal`/`full` as `incomplete` — a required check that could not run is never success.

## Result semantics

`verify.json` (schema 3) carries, at minimum:

| Field | Meaning |
|---|---|
| `result` | `passed` only if every check in the tier actually ran and actually exited zero. `failed` if any check failed. `incomplete` if a required check could not run. |
| `completion_tier_satisfied` | `true` only when `result` is `passed`. |
| `unsatisfied_required` | `[{check, reason}]` — required checks that did not run. Non-empty blocks completion. |
| `required_tier` | What the changed files demand, per the classifier. |
| `tier` | What this run actually executed. |
| `workspace_fingerprint` | Content hash of the changed-file set. Changes after a run make the artifact stale. |
| `verification_policy_fingerprint` | Content hash of the verifier's own files (`verification.policy_files` in `.claude/harness/config.json`). Editing the verifier invalidates every prior artifact. |
| `checks[]` | Per-check `{name, status, required, exit_code, duration_ms, detail}`. |

There is no code path in `tool/harness/verify` that writes `"status": "passed"` for a
command it did not run. Do not add one.

## Scoping

```
tool/harness/verify normal                       # default: diff against main
tool/harness/verify normal --base <ref>          # diff against an explicit ref
tool/harness/verify fast  --files a.dart b.dart  # an explicit file set
tool/harness/verify fast  --json-out .claude/tasks/<id>/verify.json
```

The scope is recorded in `verify.json`'s `verification_scope` and the gate recomputes
the fingerprint against that same scope — so a `--base`-scoped artifact stays valid
instead of going permanently stale against a differently-scoped default diff.

## Independent review

Optional here, and required only for the release path (`pubspec.yaml`,
`lib/morph_route.dart`, `LICENSE`; `AGENTS.md` gets a fast review) — see `review.rules` in
`.claude/harness/config.json`.
`tool/harness/review` drives it. Independent review is performed by the reviewer configured in the active global harness policy (`~/.claude/harness/current/policies/global.md`); this repo only sets risk floors.
