# Late Favorite (Ladder Volatility)

An example of a viper that **reads one market and trades another**.

It is [Late Favorite](../late_favorite/) with one change. Late Favorite needs
you to guess BTC's typical hourly move (`hourly_vol`), and any fixed guess is
wrong on quiet days and on busy ones. This version reads the move the market
itself expects for this hour from Kalshi's hourly strike ladder, through the
community raptor [`kalshi_ladder_fit`](../../../raptors/mbordash/kalshi_ladder_fit/),
and trades the hourly strike market it runs on.

## Install

1. In Build a Raptor, install **Kalshi Hourly Ladder Fit** (`kalshi_ladder_fit`)
   from the Community card. It needs no key.
2. In Build a Viper, install this viper. It paper-trades until you switch it
   live; leave it on paper for a few weeks first.

Without the raptor the viper holds and says so on its card; nothing breaks.

## The idea

    level     = oracle - basis
    move_left = ladder sigma * sigma_mult * sqrt(t / (t + fit age))
    z         = (level - strike) / move_left
    fair      = norm_cdf(z)          (for YES; 1 - that for NO)

The ladder supplies only the **volatility**; the **level** still comes from the
price feed. (Taking the ladder's center too would just restate the market's
own prices: no model, no edge.) The ladder's sigma is the move to the ladder's
close, so the viper only trades a market that closes at that same moment and
sits near the ladder's price level. Otherwise it holds and says why.

It buys the favored side when `fair` is at least `min_fair`, the ask is at
most `max_price`, and `fair - ask - taker fee` is at least `min_edge`, and holds
to settlement.

## Parameters

Same as Late Favorite, minus `hourly_vol`, plus:

- **`sigma_mult`** (default 1.0): scales the ladder's implied move. The ladder
  was well calibrated on average over 30 days of public data, but about 6-7%
  of hours moved more than two sigma (a normal curve says 4.6%). Values above 1
  make the viper more cautious about favorites.
- **`max_feed_age`** (default 90 s): holds if the ladder fit is older. The
  raptor polls every 60 s by default.
- **`basis`** still matters: the feed (Binance) and Kalshi's settlement index
  (CF Benchmarks) can differ by tens of dollars. Measure it for your coin.

## What to expect

This is an example of the pattern, not a proven strategy, and it makes no
claim to an edge. Run it on paper and compare it with Late Favorite on the
same markets: the question it answers is whether a market-implied volatility
beats a fixed guess.

Things to watch:

- It trades only markets that close with the ladder's hour, on Kalshi. One
  raptor follows one series (BTC by default); for ETH, install a second copy
  of the raptor with `series` set to `KXETHD` and point a copy of this viper's
  script at it.
- It holds to settlement. There is no stop.
- Near the close the ladder thins out and the raptor goes stale; the viper
  then holds.

## Changes

- **1.0.0:** first version.

Community content, MIT licensed. Not investment advice, and not reviewed for
profitability.
