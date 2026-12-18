// Late favorite, watched ladder: an example of a viper that reads one set of
// markets and trades another. It trades the squadron's 15-minute market and
// reads the hourly "above $X" strike ladder for the same coin, which the
// engine streams for it because the manifest declares a `watch`. No raptor,
// no polling: the ladder's books arrive on the venue's own feed.
//
// The ladder prices the move the market expects between now and the top of
// the hour. The engine fits a probit line through it (`fit.sigma`). Moves
// grow with the square root of time, so the move expected over this
// 15-minute market's remaining seconds is sigma * sqrt(t / ladder close_secs).
//
// The level still comes from the price feed (ctx.oracle minus `basis`): the
// ladder supplies only the volatility. Using the ladder's center as the level
// too would mostly restate the market's own prices.
fn entry(ctx) {
    if ctx.oracle == () || ctx.strike == () || ctx.secs_to_close == () {
        return #{ hold: "needs an oracle, a strike and a close time" };
    }
    let t = ctx.secs_to_close;
    if t > ctx.params.window_secs { return #{ hold: `more than ${ctx.params.window_secs}s to the close` }; }
    if t < ctx.params.min_secs { return #{ hold: `less than ${ctx.params.min_secs}s to the close` }; }

    // The watched ladder: `()` while it is listed, when the venue lists none
    // for this coin and hour, or after a failed listing. The status says which.
    let lad = ctx.watch.ladder;
    if lad == () { return #{ hold: `ladder: ${ctx.watch_status.ladder}` }; }
    if lad.fit == () { return #{ hold: "ladder too thin to fit (fewer than two strikes quoted both sides)" }; }
    let fit = lad.fit;
    if fit.max_resid_z > ctx.params.max_resid_z {
        return #{ hold: `ladder skewed: fit misses by ${fit.max_resid_z.round(3)} z` };
    }
    // The ladder must close at or after this market, or its sigma is for a
    // move that has already happened.
    if lad.close_secs < t { return #{ hold: "the ladder closes before this market" }; }

    // Every strike within two sigma of the center must have a fresh book: a
    // fit through stale prices is an old volatility.
    for r in lad.rungs {
        if (r.strike - fit.center).abs() <= 2 * fit.sigma {
            if r.yes == () { return #{ hold: `strike ${r.strike} has no book yet` }; }
            if r.book_age_ms > ctx.params.max_book_age_ms {
                return #{ hold: `strike ${r.strike} book ${r.book_age_ms / 1000}s old` };
            }
        }
    }

    let move_left = fit.sigma * ctx.params.sigma_mult
                  * (to_decimal(t) / to_decimal(lad.close_secs)).sqrt();
    let level = ctx.oracle - ctx.params.basis;
    // A price feed far from where the ladder centers means a wrong basis or a
    // feed problem, not an opportunity.
    if (level - fit.center).abs() > 3 * fit.sigma {
        return #{ hold: `feed ${level.round(0)} is far from the ladder center ${fit.center.round(0)}` };
    }
    let z = (level - ctx.strike) / move_left;
    let p_yes = norm_cdf(z);
    let side = if p_yes > 0.5 { "yes" } else { "no" };
    let fair = if side == "yes" { p_yes } else { 1 - p_yes };
    if fair > ctx.params.fair_cap { fair = ctx.params.fair_cap; }
    if fair < ctx.params.min_fair { return #{ hold: `fair ${fair.round(3)} below ${ctx.params.min_fair} (z ${z.round(2)}, move ${move_left.round(0)})` }; }

    let book = if side == "yes" { ctx.yes } else { ctx.no };
    if book.ask == () { return #{ hold: `no ${side} ask` }; }
    if book.ask > ctx.params.max_price { return #{ hold: `ask ${book.ask} above ${ctx.params.max_price}` }; }
    let edge = fair - book.ask - taker_fee(book.ask);
    if edge < ctx.params.min_edge { return #{ hold: `edge ${edge.round(3)} below ${ctx.params.min_edge}` }; }

    #{ buy: side, price: book.ask, shares: ctx.params.contracts,
       reason: `${ctx.asset}: fair ${fair.round(3)}, edge ${edge.round(3)}, level ${level.round(0)} vs strike ${ctx.strike}, z ${z.round(2)}, ladder sigma ${fit.sigma.round(0)} over ${lad.close_secs}s, move left ${move_left.round(0)}` }
}

// Held to the settlement: nothing to decide.
fn exit(ctx, pos) {
    ()
}
