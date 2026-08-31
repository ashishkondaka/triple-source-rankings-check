# Triple-source rankings check

A Grok Bot / Cursor **skill** (markdown recipe, not app code) for fantasy football rankings.

On every rankings question it compares, in parallel:

1. **PredictionMarketsPicks** draft board (full PPR)
2. **Sleeper** live ranks / trending / draft board
3. **X** public sentiment (browser login)

Then answers with consensus + **gaps only**.

## Install in an agent

1. Copy `SKILL.md` into your agent skills folder (or paste the recipe into a new skill).
2. On first run, the skill walks setup — **no paid API keys**:
   - PMP remote MCP: `https://predictionmarketspicks.com/api/mcp-draft/mcp`
   - Sleeper local MCP: `npx -y sleeper-mcp`
   - Optional: sign in to X in the browser for sentiment
3. Tell the agent your Sleeper username and scoring (defaults: full PPR, Sleeper, 12 teams).

## License

MIT — use and adapt freely.
