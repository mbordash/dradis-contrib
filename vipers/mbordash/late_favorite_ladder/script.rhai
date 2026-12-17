// Late favorite, ladder volatility: an example of a viper that reads one
// market and trades another. It is Late Favorite with one change: the typical
// move left to the close comes from the Kalshi hourly strike ladder (community
// raptor `kalshi_ladder_fit`), which prices the move the market expects for
// this very hour, instead of a hand-set `hourly_vol` that is wrong on quiet
// and busy days alike.
//
// The level still comes from the price feed (ctx.oracle minus `basis`): the
// ladder supplies only the volatility. Using the ladder's own center as well
// would just restate the market's prices and could never see an edge.
//
// It stops entering `min_secs` before the close: in the last minute or two
// Kalshi's settlement average is partly fixed and a small basis error
// outweighs the move left, so the market's price is the better estimate there.
fn entry(ctx) {
    if ctx.oracle == () || ctx.strike == () || ctx.secs_to_close == () {
        return #{ hold: "needs an oracle, a strike and a close time" };
    }
    let lad = ctx.signals.kalshi_ladder_fit;
    if lad == () { return #{ hold: "ladder raptor kalshi_ladder_fit has no fresh fit (install it from the Community card)" }; }

    let t = ctx.secs_to_close;
    if t > ctx.params.window_secs { return #{ hold: `more than ${ctx.params.window_secs}s to the close` }; }
    if t < ctx.params.min_secs { return #{ hold: `less than ${ctx.params.min_secs}s to the close` }; }

    // The ladder's sigma is the move to ITS close, so only use it for a market
    // that closes at the same moment, on the same coin (a ladder for another
    // coin, or a far-away strike, is the wrong ladder).
    if (ctx.now_secs + t - lad.close_secs).abs() > 5 { return #{ hold: "this market does not close with the ladder's hour" }; }
    if (lad.center / ctx.strike - 1).abs() > 0.05 { return #{ hold: "the ladder is for a different price level (another coin?)" }; }
    if lad.feed_age_secs > ctx.params.max_feed_age { return #{ hold: `ladder fit ${lad.feed_age_secs}s old` }; }

    // The fit was taken feed_age seconds ago, when more time was left: scale
    // its sigma down to the time left now (moves grow with the square root of
    // time), then by the caution multiplier.
    let move_left = lad.sigma * ctx.params.sigma_mult
                  * (to_decimal(t) / to_decimal(t + lad.feed_age_secs)).sqrt();
    let level = ctx.oracle - ctx.params.basis;
    let z = (level - ctx.strike) / move_left;
    let p_yes = norm_cdf(z);
    let side = if p_yes > 0.5 { "yes" } else { "no" };
    let fair = if side == "yes" { p_yes } else { 1 - p_yes };
    if fair > ctx.params.fair_cap { fair = ctx.params.fair_cap; }
    if fair < ctx.params.min_fair { return #{ hold: `fair ${fair.round(3)} below ${ctx.params.min_fair} (z ${z.round(2)}, move ${move_left.round(0)})` }; }

    let book = if side == "yes" { ctx.yes } else { ctx.no };
    if book.ask > ctx.params.max_price { return #{ hold: `ask ${book.ask} above ${ctx.params.max_price}` }; }
    let edge = fair - book.ask - taker_fee(book.ask);
    if edge < ctx.params.min_edge { return #{ hold: `edge ${edge.round(3)} below ${ctx.params.min_edge}` }; }

    #{ buy: side, price: book.ask, shares: ctx.params.contracts,
       reason: `fair ${fair.round(3)}, edge ${edge.round(3)}, level ${level} vs strike ${ctx.strike}, z ${z.round(2)}, ladder move ${move_left.round(0)} (fit ${lad.feed_age_secs}s old)` }
}

// Held to the settlement: nothing to decide.
fn exit(ctx, pos) {
    ()
}
