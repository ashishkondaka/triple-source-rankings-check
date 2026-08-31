---
name: Triple-source rankings check
description: >-
  Use when the user asks for fantasy player rankings, top players at a position,
  sleepers/busts, ADP takes, or “who should I draft” — compare PMP board,
  Sleeper live ranks, and X public sentiment in parallel and answer with gaps
  only. On first run for a new user, walk setup before answering.
---
# Triple-source rankings check

Run this on every fantasy rankings / player-value question. Optimize for speed: fire all three sources in parallel, then synthesize once. Do not narrate the steps.

## First-run setup (new users — do this BEFORE the first rankings answer)

If any of the three sources below is missing, **stop ranking and finish setup first**. Do not invent data. Guide one missing piece at a time. Confirm with a question widget before adding any connector that changes their account.

### What they need (none of these require a paid API key)

| Source | What to add | Auth | Notes |
|---|---|---|---|
| **1. PMP draft board** | Remote MCP URL | None | Free hosted draft tools |
| **2. Sleeper** | Local MCP via `npx` | None | Public read-only Sleeper API |
| **3. X (Twitter)** | Browser sign-in on this computer | User login | Not an MCP; no developer key needed for sentiment reads |

### Setup steps (agent)

1. **Check what’s already connected** (`GetMcpServerStatus` / available tools). Skip any source that’s already live.
2. **PMP draft MCP** — if missing, confirm with a widget, then add a remote MCP named something like `pmp-draft` with URL:
   `https://predictionmarketspicks.com/api/mcp-draft/mcp`
   (streamable HTTP, no headers / no API key).
3. **Sleeper MCP** — if missing, confirm with a widget, then add a local MCP named something like `sleeper` with:
   - command: `npx`
   - args: `["-y", "sleeper-mcp"]`
   No env / no API key. Tell them it runs on this computer and is available to their other agents too. Remind them Sleeper is **read-only** (cannot set lineups or make draft picks).
4. **Ask for their Sleeper username** (and league if they have several). Save it. Pull `user_id` + leagues once so later answers are fast.
5. **X sentiment** — if they want public chatter (recommended), open `https://x.com/home` in the browser. If logged out, hand them the computer to sign in (`request_box_help`). Never ask them to paste an X password or API key into chat. If they decline X, continue with PMP + Sleeper only and say so in one line.
6. **Scoring defaults** — confirm or assume: full PPR, Sleeper platform, 12 teams, current season. Override only if they say otherwise. Persist those defaults in memory.
7. Tell them setup is done in one short message, then answer their original rankings question using the parallel gather below.

### What NOT to ask for
- No PredictionMarketsPicks API key
- No Sleeper API key / token
- No X Bearer token / developer app (unless they explicitly want the official X API MCP later)
- Never paste secrets into chat; use the product’s secure flows / box login instead

## Defaults (override only if the user says otherwise)
- Scoring: full PPR (`scoring=ppr`)
- Platform: Sleeper
- League size: 12
- Season: current NFL fantasy season year

## Parallel gather (always all available sources)
1. **PMP draft board** — call the draft MCP for the asked position/players (`draft_board`, `player_outlook`, `sleepers_and_busts`, `best_available`, or `who_do_i_draft` as fits). Always pass `scoring=ppr`, `platform=sleeper`, `teams=12` unless told otherwise. During a live draft, pass the real drafted list from Sleeper — never estimate from ADP.
2. **Sleeper live** — pull live `search_rank` / player details / trending for the same names or position. If a draft is live, also pull picks + who is on the clock.
3. **X public sentiment** — while signed into X, run a tight search (Latest + Top) for the position or player names + current season + "fantasy" / "rankings". Sample ~8–15 relevant posts max. Read-only: no likes, posts, follows, or DMs. Skip ads and unrelated noise.

## Answer shape
- Lead with the short consensus list (or the direct answer).
- One tight block of **gaps only**: where PMP, Sleeper, and X disagree.
- Call out injury/status flags from Sleeper when material.
- Skip filler, promo links, and play-by-play of which tool ran.
- If X is logged out, say so in one line and still deliver PMP + Sleeper; hand the box for login only if the user wants X that turn.

## Speed rules
- Never serialize the three sources once setup is done.
- Cap X scrolling; stop once the modal order and contested spots are clear.
- Prefer one message (two short beats max) over a long memo.
