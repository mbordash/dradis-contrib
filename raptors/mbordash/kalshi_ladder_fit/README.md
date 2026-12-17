# Kalshi Hourly Ladder Fit

The current hour's Kalshi "above" strike ladder, reduced to two numbers a
script viper can use: the price the ladder centers on, and the one-sigma move
the ladder implies between now and the close. Every strike K quotes the
market's probability that the hour settles above K; this raptor fits a normal
curve through those quotes (a probit fit) instead of reading one strike.

Public market data from Kalshi's API: no account, no key.

## What it publishes

| field | type | meaning |
|---|---|---|
| `center` | decimal | the price where the ladder reads 50% (USD) |
| `sigma` | decimal | the ladder's implied one-sigma move to the close (USD) |
| `n_fit` | int | strikes used: quoted on both sides, spread at most 10c, mid between 3% and 97% |
| `max_resid_z` | decimal | how far the fitted curve misses the worst strike, in probit units (a fit-quality check) |
| `close_secs` | int | the hour's close, Unix seconds |
| `event` | string | the Kalshi event ticker that was fitted |

A viper turns these into a probability for any level `L` with
`norm_cdf((center - L) / sigma)`: for example, the chance BTC settles the hour
above a 15-minute market's strike, or a volatility input for a fair-value
model (`sigma` scaled by the square root of time is a ready-made forecast of
the move to the close).

## What it needs

- Nothing secret. Optional parameter `series`: `KXBTCD` (default, BTC) or
  another hourly "above" series such as `KXETHD` (ETH).
- Each poll fetches the whole ladder for the hour, about 350 KB. The default
  poll of 60 seconds with a cap of 1,440 a day stays inside the engine's
  per-host allowance. Two copies (BTC and ETH) at 60 seconds each also fit;
  at 30 seconds one copy uses the whole allowance.

## What to watch

- **It goes stale near the close.** In the last minutes of the hour only one
  or two strikes stay in the 3-97% band; with fewer than two the sample is
  marked stale and vipers read `()`. That is by design.
- **Fat tails.** On 30 days of public data the implied sigma was well
  calibrated on average, but about 6-7% of hours moved more than two sigma
  (a normal curve says 4.6%). Treat the tails with care.
- **The curve is a model.** It can miss individual at-the-money quotes by a
  cent or more; `max_resid_z` shows how well it fit this sample.
- **Polling, not streaming.** A 60-second-old fit can lag a fast market. Check
  `feed_age_secs` in your viper before acting on it.
- Kalshi settles these markets on CF Benchmarks' 60-second index average
  before the hour; the fit describes the market's view of that number.

## Script notes

The ladder response carries a lot of rule text, and the engine counts every
string inside a value passed to a function against its 16 KB string limit. The
script therefore only iterates and indexes the market list; it never passes it
to `len()` or `type_of()`.
