// The Live Tennis API's live-match list, reduced to one tracked match's
// event state. Field for field the compiled tennis raptor, as a script.

fn request(ctx) {
    let q = #{ status: "live" };
    if ctx.params.tour != "" { q.tour = ctx.params.tour; }
    #{ path: "/api/public/v1/matches", query: q }
}

// A string field, or "" for anything that is not a string.
fn str(v) { if type_of(v) == "string" { v } else { "" } }

// players.p1.name / players.p2.name, "?" when missing.
fn player(m, side) {
    let p = m.players;
    if type_of(p) != "map" { return "?"; }
    let x = p[side];
    if type_of(x) != "map" || type_of(x.name) != "string" { return "?"; }
    x.name
}

// The tracked match: sticky on `tracked` while it is still live with a score,
// else the match with the freshest score timestamp (RFC 3339 "Z" strings sort
// chronologically), ties to the lowest id. Matches with no score object carry
// no event state and are not selectable.
fn pick(live, tracked) {
    if tracked != () {
        for m in live {
            if m.id == tracked && type_of(m.score) == "map" { return m; }
        }
    }
    let best = ();
    let best_ts = "";
    let best_id = 0;
    for m in live {
        if type_of(m.score) != "map" || type_of(m.id) != "i64" { continue; }
        let ts = str(m.score.timestamp);
        if best == () || ts > best_ts || (ts == best_ts && m.id < best_id) {
            best = m; best_ts = ts; best_id = m.id;
        }
    }
    best
}

// Games won in the current set for one side: the last entry of that side's
// per-set list. Empty or missing lists read as 0 (seen on completed matches).
fn last_games(games, side) {
    if type_of(games) != "array" || games.len() <= side { return 0; }
    let s = games[side];
    if type_of(s) != "array" || s.len() == 0 { return 0; }
    let g = s[s.len() - 1];
    if type_of(g) == "i64" { g } else { 0 }
}

// One side's in-game point string ("0", "15", "30", "40", "AD"); entries can be null.
fn point(points, side) {
    if type_of(points) != "array" || points.len() <= side { return (); }
    let p = points[side];
    if type_of(p) == "string" { p } else { () }
}

// The receiver holds a break point: at AD, or at 40 while the server is below
// 40. Deuce and server advantage are not; a tiebreak never is; an unknown
// server or a missing point string is never a guess.
fn break_point(server, p1, p2, tiebreak) {
    if tiebreak || p1 == () || p2 == () { return false; }
    let s = (); let r = ();
    if server == 1 { s = p1; r = p2; } else if server == 2 { s = p2; r = p1; } else { return false; }
    if r == "AD" { return true; }
    r == "40" && (s == "0" || s == "15" || s == "30")
}

fn neutral(n) {
    #{ num_live: n, server: 0, break_point: false, is_tiebreak: false, score_age_secs: -1, stale: false }
}

fn parse(ctx, body) {
    let live = body.data;
    if type_of(live) != "array" { throw "expected { data: [...] }"; }
    let n = live.len();
    if n == 0 { this.tracked = (); return neutral(0); }
    let m = pick(live, this.tracked);
    if m == () { this.tracked = (); return neutral(n); }
    this.tracked = m.id;
    let sc = m.score;
    let sets_1 = 0; let sets_2 = 0;
    if type_of(sc.sets) == "array" && sc.sets.len() >= 2 {
        if type_of(sc.sets[0]) == "i64" { sets_1 = sc.sets[0]; }
        if type_of(sc.sets[1]) == "i64" { sets_2 = sc.sets[1]; }
    }
    let p1 = point(sc.points, 0);
    let p2 = point(sc.points, 1);
    let server = if sc.server == 1 || sc.server == 2 { sc.server } else { 0 };
    let tb = sc.is_tiebreak == true;
    let at = if type_of(sc.timestamp) == "string" { parse_rfc3339(sc.timestamp) } else { () };
    let age = if at == () { -1 } else if ctx.now_secs > at { ctx.now_secs - at } else { 0 };
    #{
        num_live: n,
        sets_1: sets_1, sets_2: sets_2,
        games_1: last_games(sc.games, 0), games_2: last_games(sc.games, 1),
        server: server,
        break_point: break_point(server, p1, p2, tb),
        is_tiebreak: tb,
        score_age_secs: age,
        match_label: `${player(m, "p1")} vs ${player(m, "p2")}`,
        tournament: str(m.tournament),
        tour: str(m.tour),
        points: if p1 != () && p2 != () { `${p1}-${p2}` } else { "" },
        score_at: str(sc.timestamp),
        stale: age > 600
    }
}
