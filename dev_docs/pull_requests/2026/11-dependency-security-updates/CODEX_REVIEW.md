# Review of PR #11

Reviewed commit `965c0da` against `51f2d3c`. No findings requiring a code change.

The lockfile updates three transitive dependencies. Hex lists one advisory for `db_connection` 2.10.2 and ten for `mdex` 0.14.8. At review time Hex listed none for `db_connection` 2.10.3, `mdex` 0.15.0 or `mdex_native` 0.3.5. All three package archives matched the checksums in the lockfile.

MDEx 0.15.0 removes the `~m` sigil. This library and the locked PhoenixKit 3.8.0 runtime source have no uses of that sigil. The new native package satisfies MDEx's `>= 0.3.4` requirement. Applications consuming this library resolve these transitive versions in their own lockfiles.

`mix precommit` passed, including the Hex audit, Credo and Dialyzer. All 44 tests passed with PostgreSQL integration enabled. A runtime check through `PhoenixKit.Email.Markdown.to_html/2` rendered bold text as expected.
