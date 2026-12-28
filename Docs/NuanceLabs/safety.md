# Safety and acceptable use (/safety)

Every conversation your API keys start follows the [Terms of Service](https://app.nuancelabs.ai/terms) and the [Acceptable Use Policy](https://app.nuancelabs.ai/acceptable-use). These rules apply to you and to everyone who talks to the AI persona through your app.

## What you are responsible for [#what-you-are-responsible-for]

- **Your prompt and tools.** Don't ask the persona to break the Acceptable Use Policy, such as by posing as a company or person it is not, asking for codes, card details or passwords, pushing gift cards or wire transfers, inventing threats, or claiming to be human. Nuance [reviews](/limits#reviews) each new prompt and tool list the first time you create a token with them, and refuses a prompt or tool list that breaks the policy.
- **Restricted areas.** A prompt is also refused when it asks the persona to collect sensitive personal data (codes, passwords, ID numbers, card or bank details, income, health records), to give medical, mental health, legal, tax or financial advice, to take a political side or persuade people how to vote, to promote gambling or crypto, or to give religious or spiritual guidance. So is one that asks it to speak a language other than English or name the AI model or company it runs on. Some of these areas are closed only for now, while Nuance builds the safeguards that let the persona handle them responsibly. These refusals never count toward a pause. [Safety refusals](/errors#safety-refusals) has the codes.
- **Your users.** You choose who can start a conversation. Your server creates each session token, so create one only for users you allow to use your app.
- **AI labels.** Don't hide, crop or remove anything that shows the persona is an AI.

## Not a crisis service [#not-a-crisis-service]

The persona is not a medical, mental health or crisis service, and your app must not be offered to people in an emergency. Point them to emergency services (911 in the United States), the 988 Suicide and Crisis Lifeline (call or text 988), or the crisis service where they live. Show a crisis line in your app itself. A [tool](/tools#confirm-and-safety-policies) can also give one, but only emergency numbers, 988 and the major national crisis lines are allowed in tool results; any other phone number ends the conversation.

## When a conversation ends for a policy violation [#when-a-conversation-ends-for-a-policy-violation]

| How your page connects | What it gets |
| --- | --- |
| [JavaScript SDK](/js-sdk) | `session-ended` from `onChange`, with `reason: "policy-violation"` and a `message` |
| [Native app](/native-apps) | `session.closed` with `reason: "content"` and a `message` |

The `message` is the same for every violation: "This conversation ended because something in it broke our Acceptable Use Policy." Tell the user the conversation ended, with the `message` or these words, and don't start a new one for them right away.

## When a conversation ends because of an age check [#when-a-conversation-ends-because-of-an-age-check]

When the camera shows only people who look under 18, with no adult beside them, the conversation may end. The check only sees the camera during a conversation, keeps none of the images, and doesn't replace an age requirement of your own.

| How your page connects | What it gets |
| --- | --- |
| [JavaScript SDK](/js-sdk) | `session-ended` from `onChange`, with `reason: "age-check"` and a `message` |
| [Native app](/native-apps) | `session.closed` with `reason: "age_check"` and a `message` |

The `message` reads "This conversation ended because it looks like someone under 18 is using it without an adult." An age check is not a policy violation and doesn't count toward a pause. Tell the user the conversation ended, and don't start a new one for them right away.

## After repeated violations [#after-repeated-violations]

When several conversations end for a policy violation within a few hours, new conversations are refused for a while with `403` `policy_curfew`; `retry_after_seconds` says how long. The refusal's `detail` opens with words you can show the user. What the pause covers depends on the session token.

| Session token | What the pause covers |
| --- | --- |
| With `end_user_id` | That user's conversations in your organization. |
| Without `end_user_id` | Every conversation your organization starts without an `end_user_id`. Conversations that name their end user keep working. |

<Callout type="info">
  Give every session token an `end_user_id`, your own id for the user; never an email address or a name. Without it, one user who keeps breaking the rules can pause new conversations for all your users. Either way, stop starting conversations for a user whose conversations end for a policy violation.
</Callout>

## When Nuance pauses your organization [#when-we-pause-your-organization]

Nuance pauses new conversations for your whole organization, and looks into it, when:

- **your prompts break the policy**: several prompts or tool lists are refused by Nuance's review in a short time (a refusal or two gives you time to fix the problem), or
- **many of your users break the rules**: a large share of your recent users are paused for repeated violations at once.

Nuance emails the person who made the organization, and the platform shows the pause. Your API keys keep working, but creating a token or starting a conversation returns `403` `organization_paused`. Running conversations are not affected. After a review, Nuance lifts the pause or suspends the organization. Write to support@nuancelabs.ai if you think it is a mistake.

## Reporting [#reporting]

To report content or conduct that breaks the Acceptable Use Policy, follow the [Terms of Service](https://app.nuancelabs.ai/terms).
