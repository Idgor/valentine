# Troubleshooting (/troubleshooting)

What to check when something goes wrong, from your first sign-in to a conversation that ends early. [Errors](/errors) explains every error code.

## Signing up or signing in shows "We couldn't complete this request" [#signing-up-or-signing-in-shows-we-couldnt-complete-this-request]

The platform's sign-in service thought the request came from a bot; the screen shows a reference code. This happens with VPNs, proxies and cloud machines. Try again from a home, office or mobile network, with any VPN turned off.

## The persona's video plays but there is no sound [#the-personas-video-plays-but-there-is-no-sound]

Browsers block sound until the user has clicked or tapped on the page. Start the conversation from a click, not when the page loads, and attach the persona's audio to an `<audio>` element, as the [Quickstart](/quickstart#page) does.

## The persona doesn't hear the user [#the-persona-doesnt-hear-the-user]

- The browser or phone may have blocked the microphone. The user has to allow it in their settings.
- Your page may have [muted the user](/talk#mute-the-user).
- In a native app, the microphone may not be sent yet. Send it as soon as your app joins the call ([Native apps](/native-apps#join-the-room)).

## The persona answers itself [#the-persona-answers-itself]

It hears its own voice through the user's speakers. Browsers cancel this echo by default; in a native app, turn on echo cancellation for the microphone ([Native apps](/native-apps#join-the-room)). It can still happen with loud external speakers, and headphones or a lower volume fix it.

## The conversation takes a while to start [#the-conversation-takes-a-while-to-start]

The persona can take up to about half a minute to get ready. Show the user that it's on its way, so the wait doesn't look broken. If they cancel before it's ready, end the conversation so it doesn't count against your [limit on conversations at once](/limits#conversations-at-once): the SDK does this when you call `disconnect()`, and a native app calls `POST /conversation/{id}/abandon`.

## A conversation won't start [#a-conversation-wont-start]

The error's status and `code` say why, and [Errors](/errors#starting-a-conversation) lists each one with what to do. The usual causes:

- `429` `capacity_unavailable` or `503` `busy`: Nuance has no capacity right now. Try again after `retry_after_seconds` ([When capacity is short](/limits#when-capacity-is-short)).
- `409` `concurrency_limit` or `429` `start_limit`: you hit a plan limit ([concurrent conversations](/limits#conversations-at-once) or [conversations started per hour](/limits#conversations-in-an-hour)).
- `401` `not_authenticated`: the session token expired or was already used. Get a new token for each conversation, right before it starts.

## The persona never speaks [#the-persona-never-speaks]

- The persona doesn't speak first. Either the user speaks, or your page sends `response.create`, as the [Quickstart](/quickstart#page) does.
- The user's microphone may not be reaching the persona: see [The persona doesn't hear the user](#the-persona-doesnt-hear-the-user).
- In a native app, keep the [events request](/native-apps#wait-for-it) open for the whole conversation; the conversation ends without it.

## The persona talks about doing something, but never calls a tool [#the-persona-talks-about-doing-something-but-never-calls-a-tool]

Your prompt should say plainly which requests need a tool ([Writing the prompt around tools](/configure#writing-the-prompt-around-tools)).

## A conversation seems stuck [#a-conversation-seems-stuck]

- If `session.started` hasn't arrived about 30 seconds after the call connected, hang up and start a new conversation.
- If about 15 seconds pass after the user's first words with no reply, transcript or tool call, hang up and start a new conversation.
- A conversation waiting on your tool isn't stuck. The persona may stay quiet until the result comes back.

## A conversation ends early [#a-conversation-ends-early]

The `session.closed` event's `reason` says why. [Follow the conversation](/follow#the-conversation-ended) lists each reason.
