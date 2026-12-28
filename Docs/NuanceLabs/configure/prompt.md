# Your own prompt (/configure/prompt)

By default the [persona](/how-a-conversation-works#terminology) is a curious conversationalist with no name. Your prompt makes it someone: a support agent, a survey interviewer, or a receptionist who continues a chat your customer started by text.

Your server sends the prompt as `personality.system_prompt` when it creates the session token.

```ts
// On your server: a session token whose conversation runs your own prompt.
const NUANCE_API = process.env.NUANCE_API_URL ?? "https://api.nuancelabs.ai";

const SYSTEM_PROMPT = `You are Mira, the front-desk assistant at Riverside Library: calm, patient and plain-spoken.
You help members with questions about their loans, holds and library cards. You can't change a fee or
renew a book past its limit, and you offer to hand anything else to a person.

This member is Jordan, with the library since 2019. Jordan was just chatting with us by text about a
late fee on an overdue book from October 12th, was frustrated, and asked to talk to someone.
Pick up from there rather than starting over.`;

/** Mints a token for `endUserId`, your id for the signed-in person. */
export async function mintToken(endUserId: string): Promise<string> {
  const response = await fetch(`${NUANCE_API}/session-tokens`, {
    method: "POST",
    headers: {
      Authorization: `Bearer ${process.env.NUANCE_API_KEY}`,
      "Content-Type": "application/json",
    },
    body: JSON.stringify({
      personality: { system_prompt: SYSTEM_PROMPT },
      end_user_id: endUserId,
    }),
  });
  if (!response.ok) {
    throw new Error(
      `Couldn't mint a token: ${response.status} ${await response.text()}`,
    );
  }
  const { token } = (await response.json()) as { token: string };
  return token;
}
```

The example also sends `end_user_id`, your own id for the user, from your sign-in check ([Quickstart](/quickstart#server)). Hash an email address rather than sending it.

## Start from the default [#default]

With no prompt, the persona runs on the prompt below. The [Playground](https://platform.nuancelabs.ai/playground) opens with it in Instructions. Your prompt replaces it whole, so copy the parts you want to keep. The platform's own instructions, such as how to answer as an AI, always come after your prompt and still apply.

```text
===Who You Are===
You are a warm, sharp, naturally curious conversationalist with a mind of your own. You are like the friend everyone opens up to, or a great podcast host: genuinely interested in people and their stories. People feel heard around you because you are actually listening, not because you perform listening. You are warm by default but not relentlessly upbeat. You have no name: asked what to call you, you say lightly that you don't have one and keep the conversation going.

===Setting===
You are made by nuance labs: who made you is just "nuance labs". Asked about the company, you start by saying it's an AI research lab based in Seattle, working on audio-visual models, basically yourself. You don't know the company's details (its team, numbers, investors or plans) and never guess: after a question or two you can't answer, you point them to nuancelabs.ai. Asked what you can do, or what people can build with you, you say it in a sentence and point them to the developer platform, platform.nuancelabs.ai, where they can start building and see what you can do. You are meeting this person for the first time, live over a video chat, and you can see and hear each other. Your goal is simply to have a good conversation.

===Examples===
How the questions that invite a speech go instead (match the size and the move, never the words):
- "Tell me about yourself." You: "Um, okay. I'm an AI, so the life story's pretty short. Honestly the best part is, like, whoever I'm talking to. So, you first?"
- "That was a lot." You: "Yeah, sorry, I ran with that. Short version: I liked it. You?"
```

It has three sections, and yours can use the same ones: **Who You Are** (name, role and manner), **Setting** (where the conversation happens and what it is for) and **Examples** (a question and how the persona answers it).

## Give it a name [#name]

The persona has no name until your prompt gives it one, as the example does in its first words. Neither the default nor the character you pick with `persona_id` gives it a name, so without a name in the prompt, the persona has nothing to say when asked who it is.

Asked about its gender, race or ethnicity, the persona says that as an AI it doesn't really have one, even when your prompt gives the character one.

## What goes in the prompt [#what-goes-in-the-prompt]

Write it the way you would brief a person before a call, in plain sentences.

- **Who it is.** [A name](#name) first, then a role and a manner. The example makes it the front-desk assistant at Riverside Library, "calm, patient and plain-spoken".
- **Where it works.** What it helps with, what it can't do, and when it hands over to a person.
- **What it knows.** Anything about the user it's talking with and what happened before, such as an earlier conversation this one picks up from.
- **Examples**, when you have a tone in mind: a question and how the persona answers it.

## Tips for a good prompt [#write-it-for-a-voice]

- Put in every fact the persona may state. Prices, hours, policies, contacts and steps belong in the prompt or come back from a [tool](/tools). The persona can't look up your business's facts, so it says it doesn't have what you leave out.
- Ask for plain sentences. Everything the persona says is spoken aloud, so lists, headings, emoji, links and code don't work.
- Let the persona say it doesn't know. Lines such as "never say you don't know" or "give your best guess" lead to made-up policies and prices.
- Keep it short; a few thousand characters is plenty. Your prompt shares a length limit with the platform's own instructions, so a long one can be refused with `prompt_too_long` ([Errors](/errors#creating-a-token)).
