# Claude Review — PR #14: Use core's shared pieces: migration reader and components

**Author:** `mdon`, from a fork; three commits (`e6ffa55`, `24e25cc`,
`cfabd55`). Replaces the closed PR #13.
**Scope:** the whole PR, merged locally onto `main` and checked against core
3.15.0, the new floor.
**Verdict:** sound. No bugs found. Three improvements and one nitpick are fixed
in the follow-up commit.

## What it does

- Reads the chain's version marker, validates the prefix and guards constraints
  through core's `PhoenixKit.Migrations.ModuleChain` (new in 3.15.0) instead of
  this module's own copies.
- Draws the people in all six lists of the user page with core's
  `<.user_avatar>` instead of hand-built initial circles.
- Raises the core requirement to `>= 3.15.0 and < 4.0.0`.

## Verification

- **Same versions read.** The marker format (`pkucn_schema:<N>`) and the default
  `unmarked_version: 0` match the old reader, so an installed site reads the
  version it read before.
- **Raising is safe for core's callers.** `PhoenixKit.Migrations.Modules`
  (`describe/2`) turns a raise into an `:error` entry, and `Repair`
  (`module_version_state/2`) turns it into `:unknown`. Neither treats it as "not
  installed".
- **The PR's rollback argument does not apply here.** Its text says the rollback
  of a wrongly generated migration drops the tables. This module's `down/1`
  only rewrites the marker. Raising is still better than answering 0.
- **Prefix rule.** Upper-case prefixes are now refused. Core's own install
  refuses them too, and `ExpectedSchema` here already validated with the same
  helper.
- **Avatar data.** Every list preloads the full user struct, so `custom_fields`
  (uploaded and OAuth pictures) is there without extra queries.
- **Row layout.** `class="shrink-0"` lands on the avatar's inner element, not on
  the flex item as before. Reading the markup, the fixed `w-10` inside still
  keeps the flex item at 40px. Not checked in a browser.

## Findings

- **IMPROVEMENT - MEDIUM (fixed):** the one deliberate behaviour change, raising
  on an unreadable catalog, had no test. `migrations_version_test.exs` now
  covers a query that returns an error and a pool that exits.
- **IMPROVEMENT - MEDIUM (fixed):** nothing tested the avatar swap. The new
  `integration/user_page_avatars_test.exs` renders all six lists, with a picture
  and with initials only.
- **IMPROVEMENT - MEDIUM (fixed):** the marker was read through core but still
  written by hand in two places. Both now use `ModuleChain.version_comment/3`.
  The SQL is unchanged, as `migrations_test.exs` pins.
- **NITPICK (fixed):** the migrations moduledoc still named the 3.14.1 floor and
  the old `DO $$` guard, and AGENTS.md did not mention `ModuleChain` or the new
  test file.
- **NOTE (no change):** the page now loads pictures from third parties. For a
  person with no picture of their own, the viewer's browser asks gravatar.com
  using a hash of their email. This is core's default, and the email is already
  shown beside the avatar. A host with a strict Content-Security-Policy must
  allow the picture hosts (core's `guides/content-security-policy.md`).
