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

How an operator uses one today: open the folder, import `manifest.json` and
`script.rhai` on their Build a Raptor page (Export from a DRADIS produces the
same two files as one bundle), read the network summary it shows (host, paths,
cadence, secret name), confirm, and set the secret it names. Raptors are not
yet published to the signed community registry; that follows when a community
viper consumes one.

Rules that the engine enforces and CI checks: one HTTPS host, a path
allowlist, GET only, a poll floor of 30 seconds and a daily cap of at most
2,880 requests, a bounded JSON answer, and a secret named `RAPTOR_<NAME>` or
one of the Setup raptor keys (never a venue key). See
[docs/SCRIPTED_RAPTORS.md](https://github.com/mbordash/DRADIS/blob/main/docs/SCRIPTED_RAPTORS.md)
in DRADIS for the manifest and the script API.
