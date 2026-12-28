# Limits, credits and capacity (/limits)

Three limits shape every [conversation](/how-a-conversation-works#terminology):

- **Credits.** A conversation is paid for by the second from your credits. You buy them on the platform.
- **Concurrent conversations.** How many conversations can run at the same time rises with what you spend, and how many can start in an hour is capped too.
- **Time limit.** A conversation runs for at most 60 minutes.

The numbers can change, so read them from the API rather than writing them into your code.

## Check your limits [#usage]

Your server can read your current limits and what you've used with [get your usage](/reference/api/server/get-your-usage):

```bash
curl https://api.nuancelabs.ai/usage -H "Authorization: Bearer $NUANCE_API_KEY"
```

Its `billing` object holds your balance (`billing.available`) and the price of an hour (`billing.per_hour`), both in millionths of a dollar: 1,000,000 is $1. Its `limits` object holds how many conversations you can run at once, how many you can start in an hour, and how many API keys you can have (`limits.api_keys`). The platform's Billing page shows the same balance, in dollars.

## Credits [#credits]

### Price [#price]

A conversation costs **$0.10 a minute** ($6 an hour), charged by the second: its time is rounded up to the whole second, with no minimum per conversation. The clock starts when the persona starts the conversation, not when you create it, so getting ready costs nothing, and a conversation that never starts costs nothing.

### Buying credits [#buying-credits]

Buy credits on the platform's Billing page, from $10 to $1,000 at a time; sales tax or VAT is added where it applies. You can also turn on **auto top-up**, which buys more with your saved card when your balance falls below a level you set, up to a monthly limit if you set one.

Credits expire 12 months after you get them, and are used soonest-expiring first. Nuance emails your organization's owners 14 days before $1 or more expires.

### Running out [#running-out]

A conversation starts only if your balance, less what your running conversations may still use to their time limits, pays for at least a minute. If it doesn't, creating a session token or a conversation is refused with `429` `credits_spent`, and its `detail` says to add credits or turn on auto top-up. A conversation that starts runs no longer than your balance pays for ([Time limit](#time-limit)).

## Concurrent conversations [#conversations-at-once]

Your plan sets how many conversations your API keys may have active at once, ones still starting included. A new one past the limit is refused with `409` `concurrency_limit`.

What you've spent in the last 30 days raises the limit. Spent is what you paid for credits or what your conversations used of credits you bought, whichever is more:

| Spent in the last 30 days | Conversations at once |
| --- | --- |
| Under $10 | Your plan's (1) |
| $10 or more | 4 |
| $250 or more | 8 |
| $500 or more | 12 |

The 30 days roll. Each purchase counts for 30 days from when you made it, auto top-ups included, and a refund or chargeback takes its purchase off. A conversation's use counts for 30 days from the day it started. So buying credits raises the limit at once, and using credits you bought earlier keeps it: to keep a limit, pay or use that much every 30 days. When what you spent stops counting the limit falls, which stops new conversations past it but never ends ones already running. Your Billing page shows what counts in the window. For more than 12, or a limit that doesn't move, [write to us](mailto:support@nuancelabs.ai).

Your server can [list your active conversations](/reference/api/server/list-active-conversations), oldest first, and [end one](/reference/api/server/end-a-conversation) by its id to free a place, such as one whose page closed without ending it. Both take your API key and work only on your organization's conversations.

- A conversation that hasn't started ends at once and spends nothing.
- A running one ends within a few seconds, once the persona leaves, and spends credits until then. It ends as if the user hung up (its `session.closed` may give the reason `error` rather than `close_requested`).
- One that already ended is left as it is.

### Conversations started per hour [#conversations-in-an-hour]

Your plan also sets how many conversations your API keys may start in any hour (`limits.hourly_conversations`). Every conversation created in the last hour counts, whether it ran, ended or never started, except one turned away with `capacity_unavailable`. Past the limit, a start is refused with `429` `start_limit`, and `retry_after_seconds` says when the oldest of the hour's conversations will be an hour old.

Your server can also create only that many session tokens in any hour, counted separately: past it, `POST /session-tokens` answers `429` `start_limit` and creates none. So create a token when the user is about to start, not when the page loads.

## Watermark [#watermark]

The persona's video carries a visible AI label until your organization spends $250 in 30 days. What counts is what you paid or used, whichever is more, the same as for [concurrent conversations](#conversations-at-once): buying credits, auto top-ups included, or using credits you bought. Free credits (your starting credits, a weekly allotment, or credits Nuance adds) don't count. While you're at $250 or more, new conversations start without the label, and a refund or chargeback that takes you below it puts the label back. A conversation keeps what it started with, in the live video and in its recording alike. The concurrency card on your Billing page marks the step where the label comes off.

## Time limit [#time-limit]

A conversation can run for up to 60 minutes. You can set a shorter limit with `max_session_seconds` in `POST /conversation`; asking for more is refused with `400` `session_too_long`.

Your balance cuts the limit too. Nuance sets aside credits for a conversation's whole time limit when it starts, and gives back what it didn't use when it ends. If you leave out `max_session_seconds`, the conversation gets as long as your balance covers, less what your running conversations have set aside, up to 60 minutes. If your balance can't cover what you asked for, or even a minute, `POST /conversation` returns `429` `credits_spent`.

When the limit is longer than 30 seconds, the persona is told to wrap up about 30 seconds before the end. The `started` event on the events request and `session.expires_at` in `session.started` both say when it ends.

## Other limits [#other-limits]

These matter less often, but you may run into them.

### Session tokens [#session-tokens]

A session token has to start its conversation within 60 seconds of being created. It starts one conversation, then works only for that conversation, until 300 seconds after it ends.

### When Nuance is short of capacity [#when-capacity-is-short]

Conversations run on shared capacity, and some of it can be taken back while a conversation runs. Nuance never puts a conversation in a waiting line: it starts within a few seconds, or it is turned away.

- No capacity now: `POST /conversation` answers `429` `capacity_unavailable` with `retry_after_seconds`. Nothing was spent, and the same token can retry while it is under 60 seconds old. The refused start doesn't count toward [conversations started per hour](#conversations-in-an-hour).
- Too many starts at once: `POST /conversation` answers `503` `busy`. Retry after `retry_after_seconds`.
- The persona getting ready: once Nuance has reserved capacity, it can take up to about half a minute, and the events request reports `preparing`.
- Capacity taken back: the conversation ends early with `session.closed` reason `error`, or the call drops first. Either way, `ended` follows on the events request.

When a start is turned away or a conversation ends early, let the user start again; a new conversation usually lands on other capacity. [Errors](/errors) explains each code.

### Keeping a conversation alive [#keep-alive]

This matters only in a [native app](/native-apps); the SDK handles it for you. Keep [polling for events](/native-apps#wait-for-it) for the whole conversation. If Nuance gets no events request for 90 seconds, it ends the conversation. A conversation your app never polls at all ends 60 seconds after it was created.

### Prompt reviews [#reviews]

Nuance reviews each new combination of prompt and tools the first time you create a token with it ([Safety](/safety#what-you-are-responsible-for)), so that first token takes a few seconds longer. The persona's instructions for using your tools count as part of the tools, and the same prompt with different tools counts as new. A combination Nuance has already reviewed isn't reviewed or counted again.

Your organization has a daily limit on reviews, counted across its API keys over any 24 hours. Past it, a token for a new prompt and tools is refused with `400` `app_review_held` ([Safety refusals](/errors#safety-refusals)), and Nuance reviews it within a day.

When a review can't finish in time, the prompt works until it does, usually within 10 minutes. If the review then refuses it, Nuance emails the person who made your organization (at most once a day), and your organization's overview on the platform lists each refused prompt with the reason.

### Size limits [#size-limits]

| What | Limit |
| --- | --- |
| A conversation | 60 minutes ([Time limit](#time-limit)). |
| An `event_id` | 512 characters. |
| An event you send | 64,000 bytes as one packet; a larger one goes as a text stream. A `session.update` and the resulting settings must each fit in one packet. |
| An event you get | 15 KiB as one packet; larger ones come as `message.part` packets. |
| An append's `content`, or a `response.create`'s `instructions` | 2,000 characters. |
| Typed words, or one tool result's `output` | 24,000 characters; an object counts as its compact JSON. Both need tools on (`responses`). |
| Images in one tool result | 4, each a base64 `data:` URL of a JPEG or PNG, scaled to fit 1,920 px. Remote URLs and file ids are not supported. |
| A floor hold | 1 to 3,600 seconds in `seconds`, and a `reason` of up to 200 characters. |
| Tools | 16 run, of up to 128 listed. A name is letters, digits, `_` and `-`, up to 64 characters; a description up to 2,000; `parameters` up to 16,000 as compact JSON. A tool past these is dropped, and the token's `warnings` name it. A tool's `annotations` over 2,000 characters of compact JSON is refused with `422` `interface_setup`. |
| The persona's instructions for using your tools | 65,536 characters, in `delegation.responses.instructions`. |
| Tool calls for one request from the user | 8 rounds of calls, then one more turn to answer. The persona also gets 60 seconds of its own working time; the time your tools take doesn't count. |
