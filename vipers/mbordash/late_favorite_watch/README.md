# Late Favorite (Watched Ladder)

An example of a viper that **reads one set of markets and trades another**,
using the multi-market reads added in DRADIS 2.1 (script API level 2).

It trades the squadron's **15-minute** market. To price it, it reads the
**hourly strike ladder** for the same coin: the "above $X" markets that close
at the top of the hour. The viper's manifest declares the ladder as a `watch`;
the engine lists it, streams the strikes near the money on the venue's own
book feed, fits a line through them, and hands the result to the script as
`ctx.watch.ladder`. There is no raptor to install and nothing is polled.

It is [Late Favorite](../late_favorite/) with one change: instead of a
hand-set `hourly_vol`, which is wrong on quiet and busy days alike, the
volatility is the move the ladder itself prices for this hour.

## Install

Needs DRADIS 2.1 or later (script API level 2); an older DRADIS refuses the
import and says so. In Build a Viper, install it from the Community card. It
paper-trades until you switch it live; leave it on paper for a few weeks
first.

## Venues

The ladder is listed on Kalshi (`KXBTCD`, `KXETHD`, `KXSOLD`, ...) and on
Polymarket International (Bitcoin and Ethereum hourly "above" events). On
Polymarket US the "above" markets were not seen listed when this was
written. Where there is no ladder the viper holds and its card says why
(`ladder: none listed for ...`); nothing breaks.

## The idea

    level     = oracle - basis
    move_left = ladder sigma * sigma_mult * sqrt(t / ladder close_secs)
    z         = (level - strike) / move_left
    fair      = norm_cdf(z)          (for YES; 1 - that for NO)

`t` is the 15-minute market's seconds to close. The ladder's `fit.sigma` is
the move it prices to the top of the hour; moves grow roughly with the square
root of time, so the move left for a market closing sooner is scaled down.
The ladder supplies only the **volatility**; the **level** still comes from
the price feed.

It buys the favored side when `fair` is at least `min_fair`, the ask is at
most `max_price`, and `fair - ask - taker fee` is at least `min_edge`, and
holds to settlement.

## Guards

It holds, with the reason on its card, when:

- the ladder is not ready (`ctx.watch_status.ladder` says why: being listed,
  none listed, or a failed listing), or too thin to fit;
- the fit misses the ladder's own prices by more than `max_resid_z` (a skewed
  ladder does not have one sigma);
- any strike within two sigma of the ladder's center has no book or a book
  older than `max_book_age_ms` (a quiet book and a dropped feed look the
  same, so the script bounds the age itself);
- the price feed is more than three sigma from the ladder's center (a wrong
  `basis` or a feed problem);
- the ladder closes before the 15-minute market (it should not happen: the
  15-minute markets inside an hour all close at or before the top of it).

At the top of each hour the watch moves to the next hour's ladder and reads
`()` for its first seconds while it is listed; the viper holds through that.

## Parameters

Same as Late Favorite, minus `hourly_vol`, plus:

- **`sigma_mult`** (default 1.0): scales the ladder's implied move. On 30 days
  of Kalshi BTC data the ladder's sigma was well calibrated on average, but
  about 6-7% of hours moved more than two sigma (a normal curve says 4.6%).
  Values above 1 make the viper more cautious about favorites.
- **`max_book_age_ms`** (default 30 s) and **`max_resid_z`** (default 0.15):
  the freshness and fit guards above.
- **`basis`** still matters: the price feed (Binance) and the venue's
  settlement index can differ by tens of dollars. Measure it for your coin.
- **`window_secs`** (default 420) and **`min_secs`** (default 60): it enters
  only between seven minutes and one minute before the 15-minute close.

## What to expect

This is an example of the pattern, not a proven strategy, and it makes no
claim to an edge. Run it on paper next to Late Favorite on the same markets:
the question it answers is whether a market-implied volatility beats a fixed
guess.

Things to watch:

- The viper card shows what the viper read on its last evaluation: the
  ladder's status, strikes streamed and quoted, the oldest book and the fit.
  Amber means not ready.
- The 15-minute market's settlement window is short; near its close a small
  basis error outweighs the move left. That is what `min_secs` is for.
- It holds to settlement. There is no stop.

## Changes

- **1.0.0:** first version.

Community content, MIT licensed. Not investment advice, and not reviewed for
profitability.
