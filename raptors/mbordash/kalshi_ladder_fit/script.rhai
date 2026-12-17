// Kalshi hourly "above" ladder -> probit fit. Each strike K quotes
// P(settle > K); on a normal model z = Phi^-1(mid) is linear in K, so a least
// squares line through the quoted strikes gives the price the ladder centers
// on (z = 0) and its implied one-sigma move to the close (-1 / slope).
// A fit, not straight-line interpolation between strikes: near the close the
// implied move is smaller than the strike spacing, and interpolating prices
// linearly between neighbors is then badly biased.

fn request(ctx) {
    // `now` in the query is load-bearing: a fixed URL is served from a ~15 s
    // CloudFront cache, so the changing close-time bounds force a fresh read.
    let now = ctx.now_secs;
    #{ path: "/trade-api/v2/markets",
       query: #{ series_ticker: ctx.params.series, status: "open",
                 min_close_ts: `${now}`, max_close_ts: `${now + 3600}`, limit: "1000" } }
}

// Acklam's rational approximation to the inverse normal CDF (about 1e-9).
fn inv_norm(p) {
    let plow = 0.02425;
    if p < plow {
        let q = (-2.0 * p.ln()).sqrt();
        return (((((-0.007784894002430293*q - 0.3223964580411365)*q - 2.400758277161838)*q - 2.549732539343734)*q + 4.374664141464968)*q + 2.938163982698783)
             / ((((0.007784695709041462*q + 0.3224671290700398)*q + 2.445134137142996)*q + 3.754408661907416)*q + 1.0);
    }
    if p > 1.0 - plow {
        let q = (-2.0 * (1.0 - p).ln()).sqrt();
        return -(((((-0.007784894002430293*q - 0.3223964580411365)*q - 2.400758277161838)*q - 2.549732539343734)*q + 4.374664141464968)*q + 2.938163982698783)
             / ((((0.007784695709041462*q + 0.3224671290700398)*q + 2.445134137142996)*q + 3.754408661907416)*q + 1.0);
    }
    let q = p - 0.5;
    let r = q * q;
    (((((-39.69683028665376*r + 220.9460984245205)*r - 275.9285104469687)*r + 138.3577518672690)*r - 30.66479806614716)*r + 2.506628277459239)*q
        / (((((-54.47609879822406*r + 161.5858368580409)*r - 155.6989798598866)*r + 66.80131188771972)*r - 13.28068155288572)*r + 1.0)
}

// A "0.4500" dollar string as a decimal, () when missing or malformed.
fn dollars(v) {
    if type_of(v) != "string" || v == "" { return (); }
    parse_decimal(v)
}

// Note: the engine counts every string nested in a value passed to a function
// against its 16 KB string limit, and the ladder carries ~350 KB of rule text.
// So the market list and its entries are only ever iterated and indexed,
// never passed to a function (not even len() or type_of()).
fn parse(ctx, body) {
    let ms = body.markets;

    // One event only: the one closing soonest (the current hour).
    let close = ();
    let event = "";
    for m in ms {
        let c = parse_rfc3339(m.close_time);
        if c != () && (close == () || c < close) { close = c; event = m.event_ticker; }
    }
    if close == () { return #{ n_fit: 0, stale: true }; }

    // Points (K, z) from strikes quoted on both sides with a tight spread.
    let ks = [];
    let zs = [];
    for m in ms {
        if m.event_ticker != event || m.strike_type != "greater" { continue; }
        let bid = dollars(m.yes_bid_dollars);
        let ask = dollars(m.yes_ask_dollars);
        if bid == () || ask == () || m.floor_strike == () { continue; }
        if !(bid > 0 && ask < 1 && bid < ask && ask - bid <= 0.10) { continue; }
        let mid = (bid + ask) / 2;
        if mid <= 0.03 || mid >= 0.97 { continue; }
        ks.push(to_decimal(m.floor_strike) + 0.01);
        zs.push(inv_norm(mid));
    }
    let n = ks.len();
    // Fewer than two points: stale (the research fell back to bracket
    // interpolation here; the lane simply sits the moment out).
    if n < 2 { return #{ n_fit: n, close_secs: close, event: event, stale: true }; }

    // Least squares z = a + b * (K - mean K).
    let mk = 0.0; let mz = 0.0;
    for i in 0..n { mk += ks[i]; mz += zs[i]; }
    mk /= n; mz /= n;
    let sxx = 0.0; let sxz = 0.0;
    for i in 0..n { let dk = ks[i] - mk; sxx += dk * dk; sxz += dk * (zs[i] - mz); }
    if sxx == 0 || sxz >= 0 { return #{ n_fit: n, close_secs: close, event: event, stale: true }; }
    let b = sxz / sxx;
    let center = mk - mz / b;
    let sigma = -1 / b;
    // How far the fitted curve misses the ladder's own mids (probability
    // points): a pre-registered secondary, since "ladder fair" is partly
    // model skew when this is large.
    let resid = 0.0;
    for i in 0..n {
        let r = (zs[i] - (mz + b * (ks[i] - mk))).abs();
        if r > resid { resid = r; }
    }
    #{ center: center.round(2), sigma: sigma.round(2), max_resid_z: resid.round(4), n_fit: n, close_secs: close, event: event, stale: false }
}
