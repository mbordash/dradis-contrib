# Tennis Live Score

One tracked live tennis match from the [Live Tennis API](https://livetennisapi.com),
reduced to the event state a script viper can read: sets and games for each
player, who is serving, whether the receiver holds a break point, whether the
game is a tiebreak, the in-game points, and how old the score is.

## What it publishes

| field | type | meaning |
|---|---|---|
| `num_live` | int | live matches in the sample; 0 is a quiet hour, not a fault |
| `sets_1`, `sets_2` | int | sets won in the tracked match |
| `games_1`, `games_2` | int | games won in the current set |
| `server` | int | serving side, 1 or 2; 0 unknown |
| `break_point` | bool | the receiver holds a break point (never in a tiebreak) |
| `is_tiebreak` | bool | the current game is a tiebreak |
| `score_age_secs` | int | age of the score's own timestamp; -1 unknown |
| `match_label` | string | "A vs B" |
| `tournament`, `tour` | string | from the feed |
| `points` | string | in-game points, e.g. 30-40 |
| `score_at` | string | the score's timestamp as the feed gave it |

The tracked match is sticky: once chosen it stays tracked while it is live,
then the freshest score takes over. A score older than ten minutes marks the
sample stale, and vipers read `()` for the raptor until a fresh one arrives.

## What it needs

- A Live Tennis API key, set in DRADIS as `RAPTOR_LIVETENNIS_KEY` (from the
  raptor's Settings tab or Setup's Raptor Secrets panel). The free tier allows
  100 requests a day; the default poll of 900 seconds with a cap of 96 stays
  inside it. Do not run two raptors on one free key.
- Optional parameter `tour`: `atp`, `wta`, `challenger`, `itf`, `juniors`,
  or blank for every tour. A misspelled tour returns an empty list, which
  looks like a quiet hour.

## What to watch

Observe-only: no viper trades on this signal, and the tracked match is chosen
for liveness, not because it maps to a listed market. Tennis has quiet hours
every day; `num_live` 0 with a healthy badge is normal.

## History

DRADIS carried a compiled tennis raptor with these fields from 1.3 to 1.9.9.
This script replaced it in 2.0.0, and this folder is the same raptor
published for import.
