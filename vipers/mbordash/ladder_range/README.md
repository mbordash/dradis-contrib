# Ladder Range (Basket)

An example of a **basket**: one decision made of legs on different markets,
bought together and held to settlement, added in DRADIS 2.2 (script API
level 2).

It buys a price range for the top of the hour out of two rungs of the
**hourly strike ladder** for the squadron's coin (the "above $X" markets that
close at the top of the hour):

| Leg | Pays $1 when |
|---|---|
| YES on "above K_low" | the close is above K_low |
| NO on "above K_high" | the close is below K_high |

With the price between the two strikes, the pair pays **$2 if the close lands
inside the range and $1 if it lands outside**: $1 for certain plus a bet on
the range. Neither leg is the trade on its own, so the script returns them as
one basket and the engine buys them together.

The manifest declares the ladder as a `watch`; the engine lists it, streams
the strikes near the money on the venue's own book feed, fits a line through
them, and hands the result to the script as `ctx.watch.ladder`. There is no
raptor to install and nothing is polled.

## Install

Needs DRADIS 2.2 or later; an older DRADIS refuses the import and says so.
In Build a Viper, install it from the Community card. It paper-trades until
you switch it live, and its baskets stay on paper until its own **Baskets**
switch is on as well. Leave it on paper for a few weeks first, and read paper
basket results as an upper bound (below).

## Venues

The ladder is listed on Kalshi (`KXBTCD`, `KXETHD`, `KXSOLD`, ...) and on
Polymarket International (Bitcoin and Ethereum hourly "above" events). On
Polymarket US the "above" markets were not seen listed when this was
written. Where there is no ladder the viper holds and its card says why;
nothing breaks. On Polymarket International set `contracts` to at least 5:
the venue fills whole shares over a 5-share minimum.

## The idea

    level  = oracle - basis
    move   = ladder fit sigma * sigma_mult
    K_low  = highest streamed strike at or below level - width_sigmas * move
    K_high = lowest streamed strike at or above level + width_sigmas * move
    P(in)  = norm_cdf((K_high - level) / move) - norm_cdf((K_low - level) / move)
    fair   = 1 + min(P(in), p_cap)
    cost   = YES ask on K_low + (1 - YES bid on K_high) + both taker fees
    edge   = fair - cost

It sends the basket when `edge` is at least `min_edge`, and holds it to
settlement.

The ladder's `fit.sigma` is the move the ladder itself prices to its close,
the same close the legs settle at, so it is used as it is. The **level**
comes from the price feed, not from the ladder's center: priced off the
ladder's own center, the range would only restate the ladder's prices. So
the viper trades only when the feed and the ladder disagree about where the
price is, by enough to clear two spreads and two fees. Whether the ladder
lags the feed often enough for that to pay is the question to test. This
viper does not claim it does.

A NO leg on a strike is priced off that strike's YES book: its ask is 1 minus
the YES bid, as deep as that bid. The script checks the depth on both sides
before it asks.

## Guards

It holds, with the reason on its card, when:

- it already holds a basket (one at a time per squadron);
- the ladder is not ready (`ctx.watch_status.ladder` says why), or too thin
  to fit;
- it is outside the entry window (`window_secs` to `min_secs` before the
  ladder's close);
- the fit misses the ladder's own prices by more than `max_resid_z`;
- the price feed is more than three sigma from the ladder's center (a wrong
  `basis` or a feed problem);
- the streamed strikes do not reach the range either side of the price;
- either strike has no book, a book older than `max_book_age_ms`, or fewer
  contracts at its price than `contracts`.

The engine then checks the basket again on its own books (prices, depth, the
cap, funding, no other position on either strike) and refuses the whole
basket if any leg fails.

## Parameters

- **`contracts`** (default 5): contracts per leg.
- **`width_sigmas`** (default 1.0): how far each strike sits from the price,
  in the ladder's implied moves. Wider ranges cost more and win more often.
- **`sigma_mult`** (default 1.0): scales the ladder's implied move. Crypto's
  tails are fat: on 30 days of Kalshi BTC data about 6-7% of hours moved more
  than two sigma, where a normal curve says 4.6%.
- **`p_cap`** (default 0.9): the most the model may give the range.
- **`min_edge`** (default 0.04): fair value minus cost required, per contract.
- **`basis`** (default 0): dollars the price feed (Binance) reads above the
  venue's settlement index. They can differ by tens of dollars; measure it
  for your coin, because the level is everything here.
- **`window_secs`** (default 1500) and **`min_secs`** (default 420): it enters
  only between 25 and 7 minutes before the ladder's close. The floor leaves
  room to send both legs, to sell one back if the other fails, and for the
  squadron's own entry cutoff.
- **`max_book_age_ms`** (default 30 s) and **`max_resid_z`** (default 0.15):
  the freshness and fit guards above.

## How a live basket is sent

No venue fills orders on different markets all or none. A live basket is
sent **one leg at a time, thinnest book first**; the later leg is
fill-or-kill at the first leg's size. If it fails, the leg already bought is
sold back at the bid (or kept, by the viper's **If a leg fails** setting),
which costs about one spread and the fees. On paper both legs fill at once at
their asks, so **paper results are the best case**: expect some live baskets
to end as small repair losses instead.

## What to expect

This is an example of the pattern, not a proven strategy, and it makes no
claim to an edge. The ladder is usually priced consistently with itself, so
most hours the viper should hold with `edge ... below` on its card; that is
the guard working. Run it on paper and compare its baskets' results with
their `edge` at entry: if the edge it sees does not show up in the results,
the feed-versus-ladder idea does not hold on your venue.

- The viper card shows the ladder's status, strikes streamed and quoted, the
  oldest book, the fit, and the basket it holds.
- The Trade Log shows each basket as one row that opens into its legs.
- It holds to settlement. There is no stop.

## Changes

- **1.0.0:** first version.

Community content, MIT licensed. Not investment advice, and not reviewed for
profitability.
