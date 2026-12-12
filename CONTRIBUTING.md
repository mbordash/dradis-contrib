# Contributing a viper

## Start in DRADIS

Write and test the viper in your own DRADIS, under Build a Viper. Run it on
paper long enough to see it trade. Then export it (the Export button) or copy
its files, and lay them out here:

```
vipers/<your GitHub login, lowercase>/<name>/
  manifest.json
  script.rhai
  README.md
```

- `<name>` must equal `name` in `manifest.json`: 3-32 characters of `a-z`,
  `0-9` and `_`, starting with a letter. Names are unique across the registry.
- Remove any `origin` field from `manifest.json` (it records where a local
  copy came from).
- Contributions under your folder are yours. To propose a change to someone
  else's viper, open an issue or ask them first.

## The README

Say what the viper does, the idea behind it, which venues and markets you ran
it on and for how long, and what an operator should watch. Be plain about how
much evidence there is: "a week on paper, 12 trades" is useful; a win rate
without a sample size is not. Markdown only; raw HTML is not rendered.

## Defaults

DRADIS runs on Kalshi, Polymarket US and Polymarket International. Prefer
defaults that are safe everywhere (small size, a modest exposure cap). If a
parameter depends on the venue or coin (a settlement-index basis, a
volatility), default it neutrally and explain in the README how to set it.

## New versions

Change the files in place and open a pull request saying what changed. The
maintainer picks the version number when publishing (MAJOR.MINOR.PATCH).
Operators who imported an earlier version see an update offer with a diff.

## Contributing a raptor

A raptor follows the same shape under `raptors/<your login>/<name>/` with
`manifest.json`, `script.rhai` and `README.md`, written and tested under Build
a Raptor in your DRADIS (2.0 or later) and exported from there. The README
says what the raptor publishes, which provider it polls, what the provider's
free tier allows and how the manifest's poll interval and daily cap stay
inside it, what secret it needs (a `RAPTOR_<NAME>` key the operator sets
themselves), and what a quiet or stale feed looks like. Never put a key in the
script, the manifest or the README. See `raptors/README.md`.

After merge, a maintainer publishes the raptor, signed, to the raptor registry
at `https://dradis.live/api/raptors/`, and it appears in the Community card of
every DRADIS 2.0 Build a Raptor page: operators see its host, secret name and
cadence in the listing, review the script, and confirm its requests before it
is saved. The signature covers the host, the path allowlist, the secret's name
and header, the poll floor and the daily cap, so a published raptor cannot be
altered to call anywhere else. New versions work as for vipers: change the
files in place, open a pull request, the maintainer picks the version number,
and operators who installed an earlier version see an Update button.

## Run the checks yourself

CI runs the same check DRADIS runs before saving a script. Locally, from a
DRADIS checkout (copy a config profile to `src/config.rs` first, as its README
says):

```
cargo run --no-default-features --features kalshi,registry-tool \
  --bin viper-registry -- check ../dradis-contrib/vipers/<login>/<name>
cargo run --no-default-features --features kalshi,registry-tool \
  --bin viper-registry -- check-raptor ../dradis-contrib/raptors/<login>/<name>
```

## Rules

- License: everything here is MIT (see LICENSE). By opening a pull request you
  license your contribution under it.
- No vipers designed to manipulate a market, and no attempts to get around
  the script sandbox. Either gets the contribution removed.
- American spelling in READMEs and comments (favor, behavior, canceled), so
  the published pages read consistently.
- Maintainers may withdraw a published version that turns out to be harmful,
  with the reason shown to operators who imported it.
