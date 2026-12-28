# Errors (/errors)

Every error the API returns is JSON. Its `detail` is a message for you, the developer; on a `422` it lists what is wrong and where. Many errors also carry a `code`, and a few add more fields.

```json
{ "detail": "…", "code": "busy", "retry_after_seconds": 3 }
```

Use the status and the `code` to tell errors apart in your code, not the text of `detail`, which can change.

## Safety refusals [#safety-refusals]

A safety refusal has `detail`, plus `type`, an `error` object and a `request_id`. Most also have a top-level `code`, but the three `400` refusals below don't, so read `error.code`.

```json
{
  "detail": "New conversations are paused after repeated violations of our Acceptable Use Policy. Try again in about 2 hours. It covers this end user's conversations.",
  "code": "policy_curfew",
  "retry_after_seconds": 7200,
  "type": "error",
  "error": {
    "type": "policy_error",
    "code": "policy_curfew",
    "message": "New conversations are paused after repeated violations of our Acceptable Use Policy. Try again in about 2 hours. It covers this end user's conversations.",
    "retry_after_seconds": 7200
  },
  "request_id": "req_01JC3M5Z8Q4T6V2X9B7N1K0F3D"
}
```

Tell errors apart by `error.type`, then by `error.code`.

- `policy_error`: Nuance's [Acceptable Use Policy](/safety) review, or its enforcement, stopped the request.
- `invalid_request_error`: the request ran into a fixed limit of the product, so you can fix it.

To ask Nuance about a refusal, send its `request_id` to support@nuancelabs.ai. The `request-id` response header repeats it, but a web page on another site can't read that header, so read it from the body.

| `error.code` | Status | `error.type` | What it means |
| --- | --- | --- | --- |
| `app_review_refused` | 400 | `policy_error` | Nuance's review refused your prompt or tools: your `personality.system_prompt`, your tools, or the persona's instructions for using them. `detail` says why, and for a [restricted area](/safety#what-you-are-responsible-for) what to remove. These refusals can count toward [pausing your organization](/safety#when-we-pause-your-organization). |
| `app_review_held` | 400 | `policy_error` | Your organization has used today's [reviews](/limits#reviews). Nuance reviews your prompt and tools within a day; if it passes, it can start conversations then. |
| `instructions_refused` | 400 | `invalid_request_error` | Your prompt or tools ask for something the persona never does, whatever the review finds: speaking a language other than English, or naming the AI model or company it runs on. A prompt or tool list with non-English characters is refused the same way, and so is one whose tools are too large to review. `detail` says what to change. These never count toward a pause. |
| `policy_curfew` | 403 | `policy_error` | Paused after repeated violations ([Starting a conversation](#starting-a-conversation)). |
| `organization_paused` | 403 | `policy_error` | Your organization is paused for review ([Creating a token](#creating-a-token)). |
| `organization_suspended` | 403 | `policy_error` | Your organization is suspended ([Any route](#any-route)). |

Every other error has only the shape at the top of this page.

## Creating a token [#creating-a-token]

Errors of `POST /session-tokens`, besides those of [any route](#any-route). Tokens are created on your server, with an API key.

| Status | `code` | What it means |
| --- | --- | --- |
| 400 | | The `personality`, your tools or their instructions are not valid, and `detail` says why. A safety refusal also has an `error.code` ([Safety refusals](#safety-refusals)). When the refusal is about your tools or their instructions, `detail` names `interface_setup.delegation.responses`. |
| 400 | `unknown_persona` | `personality.persona_id` names no character you can use. `detail` lists the ids you can send; [Personas](/configure/personas) shows each. |
| 400 | `reserved_persona` | `personality.persona_id` names a character kept for the Nuance app. `detail` lists the ids you can send. |
| 400 | `persona_unavailable` | `personality.persona_id` names a persona Nuance has retired, so no new conversation can start as it. `detail` lists the ids you can send. Conversations that already ran as it stay readable. |
| 400 | `prompt_too_long` | Your prompt and the platform's own instructions share one length limit, and `personality.system_prompt` takes it past that. `max_characters` is the longest this personality's prompt may be. |
| 400 | `unknown_interface` | The body's `interface` names something Nuance doesn't offer; `detail` lists what it offers. Leave the field out. |
| 403 | `api_not_open` | The API is paused temporarily for updates, so no token is created. The message links to the platform, which has the details. |
| 403 | `organization_paused` | New conversations for your organization are [paused](/safety#when-we-pause-your-organization), so no token is created. Its keys still work. Write to support@nuancelabs.ai if you think it is a mistake. |
| 422 | `interface_setup` | `interface_setup` holds a key or value the conversation can't run, and `detail` names it. Examples: a key other than `delegation`, `video` and `runtime_tools`; an unknown key in `delegation.responses` (`detail` says `unknown parameter`); a tool with its fields nested under `function`; more than 128 listed tools; a tool's `annotations` over its [size limit](/limits#size-limits); `none` with another key; a `runtime_tools` key that isn't one of [the persona's own tools](/configure#the-personas-own-tools), or a value other than `true`, `false` or `null`. |
| 422 | | A field breaks its limit in the [API reference](/reference/api/server/create-a-session-token), such as an `expressiveness` that isn't a number from 0 to 2 (`2.5`, `"1"`) or a `system_prompt` over its maximum length. `detail` says where. |
| 429 | `start_limit` | Your API keys have created as many tokens in the last hour as your `hourly_conversations` ([Conversations started per hour](/limits#conversations-in-an-hour)). No token is created; try again after `retry_after_seconds`. |
| 429 | `credits_spent` | Your balance, less what your running conversations may still use, doesn't pay for a minute ([Running out](/limits#running-out)), so no token is created. [Get your usage](/reference/api/server/get-your-usage) shows your balance. |

A token that is created can still carry `warnings` about what the conversation will run without ([Configure the conversation](/configure#the-answer)). A listed tool that breaks a rule, such as a `type` other than `"function"`, a name already used or reserved for the persona's own tools, or a field over its [size limit](/limits#size-limits), is dropped with a warning, not refused.

## Starting a conversation [#starting-a-conversation]

Errors of `POST /conversation`, besides those of [any route](#any-route).

| Status | `code` | What it means | What to do |
| --- | --- | --- | --- |
| 400 | | The request is not valid, such as one that sets its own `personality` (a session token's conversation takes it from the token). A safety refusal also has an `error.code` ([Safety refusals](#safety-refusals)). | Fix the request, or act on `error.code`. |
| 400 | `prompt_too_long` | `personality.system_prompt` is longer than `max_characters`. | Shorten the prompt. |
| 400 | `unknown_persona` | The token's or the request's `personality.persona_id` names no character you can use. `detail` lists the ids you can send. | Send one of them, or leave it out for the default. |
| 400 | `persona_unavailable` | The persona was retired, after the token was created or before. No conversation was created, nothing was spent, and the token is still unused. Conversations already running as it run to their end. | Create a token for one of the personas `detail` lists, or leave `persona_id` out for the default. |
| 400 | `persona_not_served` | The persona can't be served right now. It is not retired, and no conversation was created. | Try again later; write to support@nuancelabs.ai if it keeps happening. |
| 400 | `session_too_long` | `max_session_seconds` is longer than a conversation may run ([Time limit](/limits#time-limit)). | Ask for less, or leave it out. |
| 400 | `not_served` | The conversation can't be served as it is set up right now. None was created. | Try again later; write to support@nuancelabs.ai if it keeps happening. |
| 401 | `not_authenticated` | The session token is missing, expired or already used. | Create a new token for each conversation, right before it starts. |
| 403 | `api_not_open` | As for [creating a token](#creating-a-token). | |
| 403 | `organization_paused` | As for [creating a token](#creating-a-token). | |
| 403 | `legal_required` | The account that made your API key hasn't accepted the API Developer Agreement and the Acceptable Use Policy, or it failed Nuance's age check. | Sign in to the [platform](https://platform.nuancelabs.ai) with that account and accept them. Accepting doesn't lift a failed age check. |
| 403 | `legal_blocked` | The browser is in a region Nuance isn't offered in. The response's `reason` is `region`. | Don't offer conversations there; the [API Developer Agreement](https://app.nuancelabs.ai/developer-terms) doesn't allow it. Retrying doesn't help. |
| 403 | `policy_curfew` | New conversations are paused after repeated violations. The answer has `retry_after_seconds` and a `Retry-After` header. | Wait. [Safety](/safety#after-repeated-violations) explains the pause. |
| 409 | `concurrency_limit` | Your API keys already run as many [conversations at once](/limits#conversations-at-once) as you may (what you've paid or used in the last 30 days raises it). `active` says how many run, `limit` how many may. | End one first: [list your active conversations](/reference/api/server/list-active-conversations) and [end one](/reference/api/server/end-a-conversation). To raise the limit, [buy credits](/limits#conversations-at-once). |
| 429 | `start_limit` | Your API keys have started as many [conversations in the last hour](/limits#conversations-in-an-hour) as your plan allows, ended ones included. The answer has `retry_after_seconds` and a `Retry-After` header. | Try again after `retry_after_seconds`. |
| 429 | `credits_spent` | Your balance, less what your running conversations may still use, doesn't pay for a minute, or for the `max_session_seconds` you asked for ([Running out](/limits#running-out)). No conversation was created. | Add credits or turn on auto top-up on the platform's Billing page, or ask for a shorter `max_session_seconds`. |
| 429 | `capacity_unavailable` | No capacity can take the conversation within a few seconds. Nothing was spent, and the start doesn't count toward [conversations started per hour](/limits#conversations-in-an-hour). The answer has `retry_after_seconds` and a `Retry-After` header. | Try again after `retry_after_seconds`. The same token works while it is unused and under 60 seconds old; after that, use a new one. [When capacity is short](/limits#when-capacity-is-short) has more. |
| 503 | `busy` | Too many conversations are starting at once. The answer has `retry_after_seconds` and a `Retry-After` header. | Try again after `retry_after_seconds`, or after 3 seconds when there is none. |
| 503 | `unavailable` | The conversation could not be started. None was created. | Try again in a few seconds. |
| 503 | `maintenance` | Nuance is under maintenance. `detail` is a notice you can show as it is. | Try again later. |

## Ending a conversation [#ending-a-conversation]

Errors of `POST /conversation/{id}/end`, besides those of [any route](#any-route). It takes an API key.

| Status | `code` | What it means |
| --- | --- | --- |
| 404 | | The conversation doesn't exist, or it is another organization's. |
| 503 | `unavailable` | The conversation couldn't be ended right now, and nothing changed. Try again in a few seconds; ending it twice is safe. |

## Any route [#any-route]

Errors every route can return.

| Status | `code` | What it means |
| --- | --- | --- |
| 401 | `not_authenticated` | The credential is missing or wrong, or a session token has expired or was already used. A token shaped like a JWT gets this too when Nuance can't read it or doesn't accept its signature. |
| 401 | `api_key_revoked` | The API key was revoked, or the key that created the session token was. Conversations already connected keep running until they end. Create a new key. |
| 403 | `api_key_in_browser` | An API key was sent from a web page on another site. API keys are for your server; the browser gets a session token. |
| 403 | `api_key_required` | The route takes an API key (`nk_…`), as creating a token, ending a conversation and [get your usage](/reference/api/server/get-your-usage) do, and the credential is another kind. |
| 403 | `credential_not_allowed` | The credential can't call this route, such as a session token on another conversation, or an API key on a route for signed-in people. |
| 403 | `organization_suspended` | Your organization is suspended for breaking the [Acceptable Use Policy](/safety). None of its keys or tokens work, and it can't make new keys. Write to support@nuancelabs.ai to ask why or to appeal. |
| 403 | | `detail` is "Forbidden": a token that looks like a Nuance sign-in token but can't be checked right now. API keys (`nk_…`) and session tokens (`st_…`) never get this, so send one of those. |
| 404 | | The conversation doesn't exist, or your credential can't see it. The API doesn't say which. |
| 411 | | A `POST` came without a `Content-Length` header. A `POST` with no body, such as `POST /conversation/{id}/abandon`, must send `Content-Length: 0`; some HTTP clients, such as Rust's `reqwest`, leave it out. |
| 422 | | The request doesn't match the route's shape, such as an `end_user_id` with characters it can't hold. `detail` says where. |
| 500 | | Something went wrong on Nuance's side. Try again, and contact Nuance support if it keeps happening. |

## During a conversation [#during-a-conversation]

Once a conversation has started, errors come as `error` events ([Follow the conversation](/follow#errors-and-notices)), not as HTTP responses.

Most `error` events leave the conversation running. These mean it is over:

- An `error` in place of `session.started`: the conversation was refused at the start, and `error.message` says which setting is at fault.
- `output_not_ready`.
- `llm_unavailable`, `llm_rejected` or `llm_failed` as a `server_error`, after the persona couldn't reply for about 30 seconds. `session.closed` follows with `reason: "error"`.
- `session_closed`: the conversation had already closed.

After a conversation ends in an error, your server creates a new session token and your app starts again. The reasons a conversation ends are on [Follow the conversation](/follow#the-conversation-ended).

### The persona and its video [#the-persona-and-its-video]

| `error.code` | What it means |
| --- | --- |
| `llm_unavailable`, `llm_rejected`, `llm_failed` | The persona couldn't produce a reply. Its next turn tries again; after about 30 seconds without a reply the conversation ends, as above. |
| `output_not_ready` | The persona's video didn't start within 5 seconds. The conversation is over. |
| `session_closed` | The conversation closed before your append or update applied. |

### Packets, streams and sending too fast [#packets-streams-and-sending-too-fast]

The SDK handles most of these for you; they mostly matter in a [native app](/native-apps#the-data-channel).

| `error.code` | What it means |
| --- | --- |
| `rate_limit_exceeded` | Too much is waiting: your app sends faster than the conversation answers, or it sent more before `session.started` than the conversation holds while it starts. Slow down, and send nothing before `session.started`. |
| `invalid_json`, `unsupported_binary` | A packet on the topic isn't a JSON object, or isn't text. |
| `event_too_large` | A `session.update` is too large for one packet, or the settings it would leave are ([Size limits](/limits#size-limits)). A `session.update` is never sent as a text stream. |
| `message_dropped` | A text stream of yours was dropped before it was whole. Send the event again. |
| `message_too_large`, `message_not_sent` | An event meant for your app was too large to send, or the connection refused it. |

### Events the conversation can't accept [#events-the-conversation-cant-accept]

| `error.code` | What it means |
| --- | --- |
| `unknown_event_type` | The event's type isn't one the conversation knows, usually a misspelling. |
| `missing_required_parameter`, `unknown_parameter`, `invalid_type`, `invalid_value`, `string_above_max_length`, `array_above_max_length`, `integer_below_min_value`, `integer_above_max_value` | A field is missing, unknown, of the wrong type, invalid, too long, has too many items, or is out of range ([Size limits](/limits#size-limits)). `error.param` names it. Examples: a tool result over its length (the tool call waits for a shorter one); a fifth image in one result; a hold's `seconds` out of range; a `reply` that isn't a boolean (`invalid_type`); a result for a call the conversation doesn't know, or a second result for the same call (`invalid_value`); an unknown key in a `session.update` (`unknown_parameter`). |
| `unsupported_event`, `unsupported_feature`, `unsupported_parameter` | The conversation doesn't serve this event, feature or setting. Examples: `session.input_audio.append` (the user's audio goes through the microphone, not events); a remote image URL or a file id in a result; `response.conversation: "none"` (`unsupported_feature`); an output part other than text or an image; a typed message with a role other than `"user"` (`unsupported_feature`); the token's top-level `tools`, which never run. |
| `immutable_field_update` | A `session.update` changes something fixed when the token was created: the delegation `type`, the `instructions`, a tool the token didn't list or one that doesn't match its listed definition exactly (such as one copied from `session.started`), or any setting other than the tools. None of the update applies. |
| `instructions_refused` | An append, a `response.create`'s `instructions` or a hold's `reason` is in another script, asks the persona to speak another language, to name the AI model or company it runs on, or to say it is human or deny being an AI. None of it reaches the persona. |
| `command_refused` | The event can't apply right now, such as a `session.output_audio.interrupt` while the persona isn't talking, including just after a reply ended. |

### Tools [#tools]

| `error.code` | What it means |
| --- | --- |
| `delegation_type_mismatch` | Your app sent a `response.item.create` (a tool result or typed words) in a conversation whose token didn't turn tools on (`responses`). |
| `invalid_delegation_id` | An append names a `delegation_id` that isn't one of the open requests your page is handling. |
| `function_call_outputs_required` | Your app sent a `response.create` with nothing to continue while a tool call still waits for its result. |
| `delegation_failed` | A tool request failed in a way that couldn't be tied to one `response.failed`. Today every failure arrives as a `response.failed`, so handle this only as a last resort. |

### When a tool request fails [#when-a-tool-request-fails]

A tool request that fails ends with a `response.failed` nested in `response.event`, and `response.error.code` says why. The persona tells the user it couldn't finish, and it may try again.

| `response.error.code` | What happened | Try again |
| --- | --- | --- |
| `backend_unreachable` | Nuance didn't answer, or stopped answering part way. | Yes |
| `backend_unavailable` | Nuance had nothing free to work on the conversation's requests. | Yes; contact Nuance support if it keeps happening |
| `backend_capacity` | Nuance is full right now. | Yes, shortly |
| `backend_refused` | The request was refused. | No, it fails the same way |
| `backend_error` | The work started and couldn't be finished. | Maybe |
| `server_error` | A problem on Nuance's side. | Maybe |
| `no_answer` | No answer came. | |
| `call_as_text` | A tool call was written out as text instead of being made. | |
| `voice_turn` | Words for the user came where an answer was due. | |
| `too_many_steps` | The request made more [rounds of tool calls](/limits#size-limits) than one request may, and was stopped. | |
| `deadline` | The request used its [working time](/limits#size-limits). The time your tools take doesn't count. | |
| `abandoned` | Nobody is waiting for the answer any more. | |

A request dropped before any tool call went out ends with a `response.failed` whose status is `cancelled`, plus an `info` event whose `code` is `delegation_cancelled`.
