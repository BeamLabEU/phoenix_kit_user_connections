# Claude Review — PR #12: Translate the module's pages: own Gettext backend, six languages

**Author:** Tymofii Shapovalov (`timujinne`), from a fork; three commits
(`267df64`, `9d52f4a`, `3cda27c`), self-reviewed twice on the PR.
**Scope:** the whole PR, merged locally onto `main` as `66ea028` (based on
`760eeb1`; `main`'s `bd9a0d8` lockfile refresh merges cleanly).
**Verdict:** sound. No bugs found. Two medium improvements and one nitpick
fixed in the follow-up commit; two nitpicks left as they are, with the reasons
below.

## What it does

- Adds `PhoenixKitUserConnections.Gettext` (`priv/gettext`, `en et ru uk de fr`),
  `{:gettext, "~> 1.0"}` and `priv` in the Hex `files`.
- Puts every visible string of both LiveViews, their flashes, the admin tab
  label, the Modules-page stat labels and the permission description through
  it. The permission label stays plain so that core translates it.
- `mix precommit` gains `gettext.extract --check-up-to-date`. The new tests
  check that the catalogues are complete, render the pages per locale, and scan
  the sources for strings left outside gettext.

## Verification

Each claim the PR makes about core was checked against the locked core
(3.12.0) and against the floor (3.10.0):

- **Locale reaches this backend.** `PhoenixKitWeb.Users.Auth.put_gettext_locale/2`
  sets a backend locale only for `PhoenixKitWeb.Gettext` and sets the
  process-global locale to the base language (`RecipientLocale.global_locale/1`,
  so `et-EE` becomes `et`). A backend with no locale of its own reads the
  global one, so this module's catalogue answers in the reader's base language.
  Core's changelog has the global locale as the base language since 3.5.0,
  below the floor.
- **Nothing is cached in one locale.** `ModuleRegistry.all_permission_metadata/0`,
  `permission_descriptions/0` and the Modules page
  (`build_external_module_data/2`, `ext.module.module_stats()` in the template)
  call the callbacks on every render. `admin_tabs/0` is cached, but it holds
  the msgid; `Tab.localized_label/1` translates it per render through
  `gettext_backend:`.
- **No collision on the Modules card.** Core sends each stat label through
  `Gettext.gettext(PhoenixKitWeb.Gettext, label)`, so a translated label that
  matched an English msgid in core's catalogue would be translated twice. The
  only translation equal to its English text is `de` "Follows", and core has no
  "Follows" msgid.
- **Interpolation is safe.** `gettext("Reason: %{reason}", reason: block.reason)`
  substitutes once, into the translation only, and HEEx escapes the result. A
  reason containing `%{…}` or markup is shown as typed.
- **`use` order.** Both LiveViews add `use Gettext, backend: …` after
  `use PhoenixKitWeb, :live_view`, and the rendered-page tests would fail if
  the two were swapped.
- **Gate.** `mix precommit`, including the new extract check, passes on the
  merge. `mix test` with the database passes: 81 tests, 18 of them integration.

## Findings

- **IMPROVEMENT - MEDIUM (fixed):** every translation test sets *this
  backend's* locale (`Gettext.put_locale(Backend, …)` /
  `Gettext.with_locale(Backend, …)`), a path production never takes. In
  production the backend gets its language from the global locale, as
  described under Verification. The suite would stay green even if
  that inheritance broke, while every page showed English. Added
  "the locale core sets" to `gettext_test.exs`: in a fresh process with only
  `Gettext.put_locale("ru")`, it checks the tab label (through core's
  `Tab.localized_label/1`), the permission description and a flash text.
- **IMPROVEMENT - MEDIUM (fixed, documented):** the user page gets its language
  only because of its module name. With
  `config :phoenix_kit, host_live_view_locale: :leave`, core leaves the global
  locale alone for views it does not count as its own. It decides that from the
  `"Elixir.PhoenixKit"` name prefix (`leave_host_locale?/1` → `kit_view?/1`),
  not from the route. `Web.UserConnections` is mounted by the *host*, so a
  rename or a host-side wrapper outside that namespace would show English on
  such hosts, and no test would notice. Recorded as an AGENTS.md landmine.
  It was not pinned in a test, because `leave_host_locale?/1` is
  undocumented core API.
- **NITPICK (fixed):** the backend's moduledoc said to run
  `mix gettext.extract --merge`. A plain `--merge` keeps a removed string as a
  `#~` obsolete entry, which `gettext_test.exs` refuses. It now gives the same
  command as AGENTS.md (`--merge --on-obsolete delete`).
- **NITPICK (fixed, pre-existing staleness):** AGENTS.md said "Only the
  migration tests touch the database" and that "both LiveViews have no tests".
  Both were already wrong after PR #10 and are more wrong after this PR. Both
  lines now say what the tests cover.
- **NITPICK (not fixed):** the `setup`/`on_exit` blocks in the four new test
  files restore the *global* locale, but the tests set the *backend's*.
  `on_exit` also runs in another process, so the restore has no effect either
  way. It is harmless, because each test runs in its own process and the
  locale cannot leak. Removing it would only churn the contributor's files.
- **NITPICK (not fixed):** `:gettext` in `extra_applications` is redundant,
  since a runtime dep is started anyway. It is harmless and matches core's
  `mix.exs`.

## Not covered

- The wording of the translations was not reviewed. It follows core's
  catalogue, as the PR describes, and the author's own two review rounds
  covered it.
- `test/support/text_scan.ex` was read for intent, not audited line by line.
  Its fail-first cases in `translation_test.exs` pin the shapes it recognises.

## Re-check against core 3.15.0 (2027-01-01)

The review above was done on core 3.12.0. Checked again with 3.15.0 as the
floor:

- `Tab.localized_label/1` still translates through `gettext_backend:`.
- `leave_host_locale?/1` still recognises the kit's views by the
  `"Elixir.PhoenixKit"` name prefix, so the AGENTS.md landmine stands.
- `<.time_ago>` still renders the server's text by default. The new `live` mode
  is opt-in and not used here.
- The translation tests pass on 3.15.0. No change needed.
