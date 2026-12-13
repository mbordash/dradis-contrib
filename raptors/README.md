# Raptors

Raptors are DRADIS's signal scouts: each polls one outside REST provider and
publishes the fields its manifest declares. Script vipers read them as
`ctx.signals.<name>`. A raptor contributed here is a **scripted raptor**
(DRADIS 2.0 and later, Build a Raptor): two script functions, `request(ctx)`
and `parse(ctx, body)`, with the engine owning the network, the schedule, the
daily request budget and the secret.

```
raptors/<publisher>/<name>/
  manifest.json   name, host, paths allowlist, poll interval and cap, secret name, declared fields, params
  script.rhai     fn request(ctx) and fn parse(ctx, body)
  README.md       what it publishes, from where, what it needs, what to watch
```

How an operator uses one: open **Build a Raptor** in DRADIS 2.0, press
**Browse community raptors** in the Community card, read the entry (host,
secret name, cadence and fields are listed), press **Review**, read the script
and the network summary, confirm, and set the secret it names from the raptor's
Settings tab. Every raptor merged here is published by a maintainer, signed, to
`https://dradis.live/api/raptors/`; the engine checks the signature and the
signed index before it shows the review, and refuses a withdrawn version.

Rules that the engine enforces and CI checks: one HTTPS host, a path
allowlist, GET only, a poll floor of 30 seconds and a daily cap of at most
2,880 requests, a bounded JSON answer, and a secret named `RAPTOR_<NAME>` or
one of the Setup raptor keys (never a venue key). See
[docs/SCRIPTED_RAPTORS.md](https://github.com/mbordash/DRADIS/blob/main/docs/SCRIPTED_RAPTORS.md)
in DRADIS for the manifest and the script API.
