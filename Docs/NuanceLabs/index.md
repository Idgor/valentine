# Overview (/)

## What Nuance Live is [#what-it-is]

Nuance Live puts an AI character, called a persona, on your web page or in your app, and your users have a live conversation with it. They see its face and hear its voice, and it listens, answers out loud and reacts as they speak. You decide who it is: you pick one of our characters for its face and voice, and you write a prompt that gives it a name, a role and the facts it needs. You can also give it tools, which are functions in your own code that it can call during the conversation, such as checking a delivery date or looking up an order.

<Callout type="info">
  Nuance Live is in preview. The JS SDK and the API's routes and events can still change, and capacity is limited, so a conversation can be turned away at the start or end early. [Limits, credits and capacity](/limits) has the details.
</Callout>

## Where to go next [#where-to-go-next]

<Cards>
  <Card title="Quickstart" href="/quickstart">A persona greeting you in a web page, in about ten minutes.</Card>
  <Card title="How a conversation works" href="/how-a-conversation-works">Your server, your page and Nuance, step by step.</Card>
  <Card title="Configure the conversation" href="/configure">Every setting your server sends in the session token request.</Card>
  <Card title="Native apps" href="/native-apps">iOS, Android and the rest, without the SDK.</Card>
  <Card title="GitHub examples" href="https://github.com/nuance-labs-ai/nuance-apps-lab" external>Working apps to run, read and copy.</Card>
</Cards>

## FAQ [#faq]

### Can I bring my own LLM? [#own-llm]

Yes, as a [tool](/tools). The persona runs on Nuance's LLM, which is built for live conversation: it decides what to say and how to say it. Use your own LLM for what it does best, such as working through your data, and let the persona put the answer in its own words. You can have your LLM write every word the persona says, but expect the conversation to feel less natural, for two reasons: our LLM is what gives the persona its conversational personality, and each reply has to wait for your LLM, which can take a few seconds. If you do, plan how your app handles that wait.

### Can I bring my own voice? [#own-voice]

Not currently. Each persona's face and voice are generated together, which is a large part of what makes Nuance's personas so natural.

### Can I use my own avatar? [#own-avatar]

Not currently. Nuance generates each persona's face, voice and movement together. A face made from a photo or a short video ends up moving in a more generic, less natural way, and it could be used to impersonate a real person.

### Which languages does the persona speak? [#languages]

English only. It speaks and understands English.

### Can I change how the persona takes turns? [#turn-taking]

No. The persona decides when the user has finished speaking and when to let itself be interrupted. After its first few replies, a short "mm-hmm" or "yeah" from the user keeps it talking, while other words cut it off.
