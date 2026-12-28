# Get your usage (/reference/api/server/get-your-usage)

`GET /usage`

Your organization's limits, your balance and price (`billing`), and how many conversations its API keys hold active now, ones still starting included. Check it before starting a conversation to avoid a 409 or 429.

Authentication: `Authorization: Bearer <token>`. Token: An API key from your organization's API keys page on the platform, `nk_…`. Server only.

Response 200: Successful Response

Content type `application/json`, Usage.

What your organization's API keys may use, and what your balance is.

| Field | Type | Description |
| --- | --- | --- |
| `limits` | ApiLimits | Your organization's limits. |
| `limits.concurrent_sessions` | integer | Conversations your API keys may hold active at once, ones still starting included. From 0 to any. |
| `limits.api_keys` | integer | Live API keys your organization may hold at once. From 0 to any. |
| `limits.hourly_conversations` | integer | Conversations your API keys may start in any hour, ended ones included, and session tokens they may mint in any hour. Past it, a create or a mint answers 429 `start_limit`. From 0 to any. |
| `billing` | Billing \| null | Your balance and price, in millionths of a dollar. It decides whether a conversation starts. |
| `billing.available` | integer | What your API keys can spend now: your credit, less what your conversations have used, running ones so far. A conversation starts only when this, less what running ones may still use, pays for a minute. |
| `billing.per_hour` | integer | What an hour of conversation costs. Conversations are charged by the second at this price. |
| `billing.spent_cents` | integer | What counts toward your conversations-at-once limit, in US cents: what you paid, or used of credit you bought, in the last `window_days` days, whichever is more. Default: `0`. |
| `billing.window_days` | integer | How many days `spent_cents` looks back. |
| `billing.concurrency` | SpendTier[] | The conversations at once each amount spent allows, from nothing up. |
| `billing.concurrency[].paid_cents` | integer | The least spent, in US cents. |
| `billing.concurrency[].concurrent_sessions` | integer | The conversations at once it allows. |
| `active_sessions` | integer | Conversations your API keys hold active now, ones still starting included. A new one answers 409 once this reaches `limits.concurrent_sessions`. |

Errors: [Errors](/errors) lists each status and `code` this route can answer.