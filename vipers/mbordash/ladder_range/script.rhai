// Ladder range: an example basket. It buys a price range for the top of the
// hour out of two rungs of the hourly "above $X" strike ladder, which the
// engine streams for it because the manifest declares a `watch`:
//
//   YES on "above K_low"   pays $1 if the close is above K_low
//   NO  on "above K_high"  pays $1 if the close is below K_high
//
// With the price between the two strikes, the pair pays $2 if the close lands
// inside the range and $1 if it lands outside: $1 for certain plus a bet on
// the range. The two legs are one decision, so they go out as one basket.
//
// Fair value: 1 + P(close inside the range). The level comes from the price
// feed (ctx.oracle minus `basis`); the size of the move to the close comes
// from the ladder's own fit (`fit.sigma`, the market's implied move to this
// same close). Using the ladder's center as the level too would only restate
// the ladder's prices, so this viper trades only when the feed and the ladder
// disagree about where the price is. That is a hypothesis to test in paper,
// not a known edge.
fn entry(ctx) {
    if ctx.basket != () { return #{ hold: `holds basket ${ctx.basket.id}` }; }
    if ctx.oracle == () { return #{ hold: "needs a price feed" }; }

    let lad = ctx.watch.ladder;
    if lad == () { return #{ hold: `ladder: ${ctx.watch_status.ladder}` }; }
    let t = lad.close_secs;
    if t > ctx.params.window_secs { return #{ hold: `more than ${ctx.params.window_secs}s to the ladder's close` }; }
    if t < ctx.params.min_secs { return #{ hold: `less than ${ctx.params.min_secs}s to the ladder's close` }; }
    if lad.fit == () { return #{ hold: "ladder too thin to fit (fewer than two strikes quoted both sides)" }; }
    let fit = lad.fit;
    if fit.max_resid_z > ctx.params.max_resid_z {
        return #{ hold: `ladder skewed: fit misses by ${fit.max_resid_z.round(3)} z` };
    }

    let move = fit.sigma * ctx.params.sigma_mult;
    let level = ctx.oracle - ctx.params.basis;
    // A feed far from the ladder's center means a wrong basis or a feed
    // problem, not an opportunity.
    if (level - fit.center).abs() > 3 * fit.sigma {
        return #{ hold: `feed ${level.round(0)} is far from the ladder center ${fit.center.round(0)}` };
    }

    // The range: the highest strike at least `width_sigmas` moves below the
    // level and the lowest at least that far above it.
    let gap = move * ctx.params.width_sigmas;
    let lo = ();
    let hi = ();
    for r in lad.rungs {
        if r.strike <= level - gap { lo = r; }
        if hi == () && r.strike >= level + gap { hi = r; }
    }
    if lo == () || hi == () {
        return #{ hold: `the streamed strikes do not reach ${ctx.params.width_sigmas} moves (${gap.round(0)}) either side of ${level.round(0)}` };
    }

    // Both books present, fresh and deep enough. The NO leg on K_high is
    // priced off its YES book: its ask is 1 minus the YES bid, as deep as
    // that bid.
    let n = ctx.params.contracts;
    for r in [lo, hi] {
        if r.yes == () { return #{ hold: `strike ${r.strike} has no book yet` }; }
        if r.book_age_ms > ctx.params.max_book_age_ms {
            return #{ hold: `strike ${r.strike} book ${r.book_age_ms / 1000}s old` };
        }
    }
    if lo.yes.ask == () || lo.yes.ask_depth == () || lo.yes.ask_depth < n {
        return #{ hold: `strike ${lo.strike}: fewer than ${n} YES at the ask` };
    }
    if hi.yes.bid == () || hi.yes.bid_depth == () || hi.yes.bid_depth < n {
        return #{ hold: `strike ${hi.strike}: fewer than ${n} NO at the ask (YES bid)` };
    }
    let ask_lo = lo.yes.ask;
    let ask_hi = 1 - hi.yes.bid;

    let p_in = norm_cdf((hi.strike - level) / move) - norm_cdf((lo.strike - level) / move);
    if p_in > ctx.params.p_cap { p_in = ctx.params.p_cap; }
    let fair = 1 + p_in;
    let cost = ask_lo + ask_hi + taker_fee(ask_lo) + taker_fee(ask_hi);
    let edge = fair - cost;
    if edge < ctx.params.min_edge {
        return #{ hold: `range ${lo.strike}-${hi.strike}: fair ${fair.round(3)}, cost ${cost.round(3)}, edge ${edge.round(3)} below ${ctx.params.min_edge}` };
    }

    #{ basket: [
         #{ market: `watch:ladder:${lo.strike}`, side: "yes", price: ask_lo, shares: n },
         #{ market: `watch:ladder:${hi.strike}`, side: "no",  price: ask_hi, shares: n },
       ],
       reason: `${ctx.asset}: range ${lo.strike}-${hi.strike} around ${level.round(0)}, P(in) ${p_in.round(3)}, fair ${fair.round(3)}, cost ${cost.round(3)}, edge ${edge.round(3)}, ladder center ${fit.center.round(0)}, move ${move.round(0)} over ${t}s` }
}

// Baskets are held to settlement; exit() is never called for a leg.
fn exit(ctx, pos) {
    ()
}
