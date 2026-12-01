# Vibe Review — PR #11 "Update db_connection and MDEx for security advisories" + post-0.4.0 main commits

**Scope:** PR #11 (merge `8fdc2a3`, reviewed against `51f2d3c`) and the direct
commits on `main` since the 0.4.0 release (`5ab7fcb`): `92bd194`, `63f69c8`,
`0356838` (core floor 3.5.0), `51f2d3c`, plus the pending `mix.lock` refresh in
the working tree (phoenix_kit 3.8.0 → 3.10.0 and the transitive set).

## What the changes are

- PR #11: lockfile-only. `db_connection` 2.10.2 → 2.10.3 (EEF-CVE-2026-133555,
  affected range `>= 1.1.0 and < 2.10.3`) and `mdex` 0.14.8 → 0.15.0 with
  `mdex_native` 0.3.5 (16 mdex advisories).
- `0356838`: raises the `:phoenix_kit` pin to `>= 3.5.0 and < 4.0.0` and drops
  the feature detection that only existed for older cores (test_helper
  exclusions, doc floors). No `lib/` changes — `lib/` already calls core
  directly (grep confirms no `Code.ensure_loaded?/function_exported?/apply`
  fallbacks remain).
- `63f69c8`, `51f2d3c`, `92bd194`: dependency refreshes; `92bd194` also dates
  the 0.4.0 CHANGELOG entry and touches `expected_schema_test.exs`.
- Working tree: a further `mix deps.get` refresh (ecto/ecto_sql 3.15.0,
  eqrcode 0.3.0, etcher 0.29.3, ex_aws 2.8.3, ex_aws_s3 2.6.1, fresco 0.17.1,
  h2 0.19.1, hackney 4.12.5, leaf 0.13.8, phoenix_kit 3.10.0,
  phoenix_kit_templates 0.2.6, wax_ 0.7.1, webtransport 0.5.14).

## Verification performed

- Pin consistency: `mix.exs`, `AGENTS.md` and `core_pin_conformance_test.exs`
  all carry `>= 3.5.0 and < 4.0.0`; the test's admit/reject lists match the pin
  (admits 3.5.0–3.9.9, rejects ≤ 3.4.9 and 4.0.0). No stale `2.22.3`/`2.65.0`
  floor references remain in code, tests or docs except historical CHANGELOG
  entries (correct — they describe past releases).
- The removed test_helper exclusions are safe: core's
  `PhoenixKit.TestSupport.ModuleChainCheck.build_alone/4` exists in the locked
  core 3.10.0 (`deps/phoenix_kit`).
- mdex 0.15.0 removed the lowercase `~m` sigil: no `~m` sigil use in this
  repo's `lib/`, `test/`, `config/` or in core 3.10.0's source.
- Advisory scan: every locked package (95) queried against the Hex advisories
  API; all 232 affected-version ranges evaluated against the locked version —
  none match. PR #11's bump resolves EEF-CVE-2026-133555 (db_connection) and
  the mdex advisories; the refreshed lock is advisory-clean as well.
- Gate: `mix precommit` (compile `--warnings-as-errors`,
  `deps.unlock --check-unused`, `mix hex.audit`, format check, credo
  `--strict`, dialyzer) — see result below. `mix test` — 44 tests, 0 failures,
  PostgreSQL integration enabled (core chain applied V237→V238 on core 3.10.0,
  module chain V1 replayed), proving the floor-bump claim against a current
  core, not just 3.5.0.

## Findings

- **NITPICK (fixed):** `lib/phoenix_kit_user_connections/migrations.ex` moduledoc
  still said "V188 is why the package requires core 2.22.3 or later" after the
  floor moved to 3.5.0 — doc drift from `0356838`. Reworded to name the 3.5.0
  floor (held by `core_pin_conformance_test.exs`) as well past V188.
- **IMPROVEMENT (applied):** the working-tree `mix.lock` refresh was uncommitted.
  `mix deps.get` reproduces it exactly; committing it as an "Update dependencies"
  commit matches the repo cadence and locks the advisory-clean set.
- No BUG findings. Landmines re-verified intact: `Block.changeset/2` still caps
  `reason` at 255 with `count: :codepoints`; the three
  `unique_constraint/3` names are unchanged; `reconcile_pair_conflict/2` still
  turns `:pair_exists` into the post-commit answer; `get_relationship/2` keeps
  its three-query shape.

## Gate result

`mix precommit`: PASS (see commit). `mix test`: 44 tests, 0 failures with
PostgreSQL.
