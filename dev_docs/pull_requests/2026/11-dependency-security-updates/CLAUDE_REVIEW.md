# Claude Review — everything unreleased since 0.4.0 (PR #11 + direct commits on `main`)

**Scope:** `0.4.0..a9ee79b`, i.e. PR #11 (merge `8fdc2a3`) and the direct
commits `92bd194`, `63f69c8`, `0356838` (core floor 3.5.0), `51f2d3c`,
`14ff7f5`, `faaeddc`, `311f453` and `a9ee79b` ("Lib upgrades", lockfile only,
newer than the Codex and Vibe reviews). Done as the pre-release pass for 0.5.0.

## What shipped since 0.4.0

- `:phoenix_kit` requirement `>= 2.65.0 and < 4.0.0` → `>= 3.5.0 and < 4.0.0`,
  with the pin test's admit/reject lists, AGENTS.md and the migrations
  moduledoc updated to match.
- The test-helper feature detection for `ModuleChainCheck` /
  `expected_schema/0` (needed only for cores up to 2.64.1) removed, along with
  the `:requires_module_chain_check` / `:requires_core_expected_schema` tags.
- Lockfile refreshes. No `lib/` behaviour change: the only `lib/` diff is one
  moduledoc sentence.

## Verification

- The pin is consistent everywhere it appears (`mix.exs`,
  `core_pin_conformance_test.exs`, AGENTS.md, migrations moduledoc). Apart from
  historical CHANGELOG entries, nothing still names an older floor as current.
- Removing the test-helper detection is safe: the locked core ships
  `PhoenixKit.TestSupport.ModuleChainCheck.build_alone/4`, and 3.5.0 is past
  the release that added it.
- `a9ee79b` bumps etcher, gettext, leaf, mdex 0.15.0 → 0.15.1, mdex_native
  0.3.5 → 0.3.6, tessera and yaml_elixir 2.12.2 → 2.13.0. Since the Vibe review,
  Hex has published **EEF-CVE-2026-140436** against yaml_elixir `< 2.13.0`, and
  this commit is what clears it.
- Advisory scan: all 95 locked Hex packages were checked against every
  `security_advisories` range on hex.pm. None match.
- Landmines unchanged: `Block.changeset/2` codepoint cap, the three
  `unique_constraint/3` names, `reconcile_pair_conflict/2`, and the
  LEAST/GREATEST connection index in V1.

## Findings

- **IMPROVEMENT - MEDIUM (fixed):** `README.md`'s install snippet still asked
  for `{:phoenix_kit_user_connections, "~> 0.2"}`. That resolves to the newest
  0.x, so it worked, but it named a release three versions back. It also said
  nothing about the core requirement, about `mix phoenix_kit.update` running
  this module's own migration chain, or about the host having to mount
  `Web.UserConnections` at the prefixed `/profile/connections` (the module
  doesn't route that page, and its tabs patch to that path). Since the README is
  the HexDocs landing text for installers, all four went in, with the snippet
  set to `~> 0.5`.
- **NITPICK (fixed):** the published 0.4.0 CHANGELOG entry contradicted itself.
  Under "Changed" it said the pin was widened to `>= 2.65.0 and < 4.0.0` and
  also that 0.4.0 "Requires `phoenix_kit` `>= 2.22.3 and < 3.0.0`". The second
  bullet came from an intermediate, unreleased pin. It is removed, and the
  surviving bullet now names what 0.4.0 replaced (`was ~> 2.0`).
- **NITPICK (no change):** the CHANGELOG has no "Unreleased" section, so
  post-release commits went undocumented until release time. AGENTS.md
  deliberately keeps CHANGELOG entries in the release commit, so this stays
  as is. The 0.5.0 entry was written from `git log 0.4.0..HEAD`.
- **NITPICK (fixed, after the first pass):** AGENTS.md's Testing section still
  said `test_helper.exs` excludes `:requires_module_chain_check` against a core
  without `ModuleChainCheck`. `0356838` removed that exclusion, so the sentence
  now ends at the `:integration` exclusion.
- No BUG findings.

## Release readiness

0.5.0 (minor: the raised core floor drops hosts on older cores). After this
review the maintainer raised the floor further, to `>= 3.10.0 and < 4.0.0`
(the locked core, which the gate and tests ran against). The pin test,
AGENTS.md, README, migrations moduledoc and the 0.5.0 CHANGELOG entry follow it. The version
bump and CHANGELOG entry are in the release commit. Gate result is in the
commit message.
