# Vibe Review — PR #12: Translate the module's pages: own Gettext backend, six languages

**Author:** Tymofii Shapovalov (`timujinne`), from a fork; merged locally onto
`main` as `66ea028` (follow-up polish `9d52f4a`, `3cda27c` and the post-merge
`ca83938` are already in the tree this review ran against).
**Scope:** the whole PR — the Gettext backend, both LiveViews and their
templates, `module_stats/0` / `permission_metadata/0` / `admin_tabs/0`, the
catalogues, and the new tests (`gettext_test.exs`, `translation_test.exs`,
`text_scan.ex`, `page_render.ex`, the two integration tests).
**Verdict:** sound design; the locale-plumbing claims all check out against
the locked core. No bug in the shipped code. Three weaknesses in the PR's own
scanner test infrastructure, all fixed here with fail-first tests (below).
Two nitpicks left as they are, with reasons.

## Verification (independent of the earlier review)

- **Per-render translation, no caching.** Core's
  `ModuleRegistry.all_permission_metadata/0` maps `permission_metadata/0`
  over the modules on every call (checked in `deps/phoenix_kit`), so the
  in-function `gettext/1` in `permission_metadata/0` and `module_stats/0`
  follows the reader's locale. The admin tab label goes through
  `Tab.localized_label/1` with `gettext_backend:`, exercised per locale by
  `gettext_test.exs`.
- **No double-translation on the Modules card.** Core looks each stat label
  up in its own catalogue. Grepped core's catalogues (de es et fr it pl ru uk
  zh): core has **no** "Follows" or "Blocks" msgid, so the one translation
  equal to its English text (`de` "Follows") passes through core's lookup
  unchanged, and every other translation is a non-English word that matches
  no core msgid.
- **The two "Blocked" senses are genuinely distinct entries** (tab label vs
  `pgettext` "blocked on a date" prefix) and differ where the grammar
  requires it: ru "Заблокированные"/"Заблокирован", uk
  "Заблоковані"/"Заблоковано", fr "Bloqués"/"Bloqué".
- **`use Gettext, backend: …` sits after `use PhoenixKitWeb, :live_view`** in
  both LiveViews; the rendered-page tests answer from this module's catalogue
  and would fail on a swap.
- **Interpolation and punctuation:** bindings are test-enforced per locale;
  `fr` keeps the space before the colon ("Motif : %{reason}").
- **Packaging:** `priv` is in the Hex `files` (asserted by a test) and
  `mix precommit` runs `gettext.extract --check-up-to-date`.
- **Baseline gate:** `mix test` green on the merge state (82 tests, DB up,
  integration included).

## Findings

- **IMPROVEMENT - MEDIUM (fixed):** the source scanner's `read_braces/3`
  counted braces inside quoted strings. A lone `{` in a string inside a
  `{…}` HEEx expression swallowed the rest of the file into the expression,
  so untranslated text after it was never flagged — a silent miss of exactly
  what the scanner exists to prevent (reproduced:
  `{gettext("a { b")}</p><div>Hello</div>` scanned clean). A lone `}` ended
  the expression early and flagged the rest of the string as a stray text
  node (false positive). `read_braces` is now quote- and escape-aware (same
  state machine as `split_args/5`/`skip_call/3`); every character still
  lands in the accumulator, the quote state only steers depth counting.
  Fail-first tests added in `translation_test.exs` ("a brace inside a quoted
  string is text, not structure"), red before the fix, green after.
- **IMPROVEMENT - MEDIUM (fixed):** single-quoted prose attributes were not
  scanned — `read_tag` accepts `title='…'` but `attribute_value` only parsed
  `"…"` and `{…}`, so `title='Hello'` passed silently. Added the `'…'`
  clause plus a fail-first test.
- **IMPROVEMENT - LOW (fixed):** the source-scan allow-list matched on the
  literal alone (`{path, literal}`), so any future offender in
  `lib/phoenix_kit_user_connections.ex` reusing the word "Connections" — an
  untranslated flash, say — would have been silently allowed. It now matches
  the whole offender tuple (`{:label, "Connections"}`), kind included.
- **NITPICK (not fixed):** `de` translates "Follows" as "Follows", so German
  shows the English word on the admin statistics card and the Modules card.
  It is consistent Denglish across the whole `de` catalogue ("Einseitige
  Follows", "mit Follows"), core's catalogue has no "Follows" msgid to follow
  (core uses "Follower" for "Followers"), and rewording a catalogue is the
  maintainer's call — recorded here rather than changed unilaterally.
- **NITPICK (not fixed, agrees with the earlier review):** the
  `setup`/`on_exit` blocks in the new test files restore the *global* locale
  while the tests set the *backend's*, and `on_exit` runs in another process
  — dead code, harmless because each test runs in its own process. Left to
  avoid churning the contributor's files.
- **NITPICK (not fixed):** `:gettext` in `extra_applications` is redundant
  (a runtime dep is started anyway); harmless and matches core's `mix.exs`.

## Not covered

- Translation wording beyond the structural checks (bindings, plurals,
  fuzzy/obsolete entries, per-locale render) — that needs a native speaker.
- Scanner shapes still unrecognised and now documented by omission:
  `<% %>` tags containing `%>` inside a string, charlist (`'…'`) tab labels,
  sigils with braces inside `{…}` expressions.

## Gate

`mix test`: 84 tests, 0 failures (82 at the merge + 2 new fail-first tests).
`mix precommit` run after the fixes — see the commit that carries this review.
