---
name: draft-message
description: "Draft a Slack message, announcement, or async reply. Takes rough ideas or bullet points and produces a polished message matching the user's voice and the audience. Use when asked to draft, help write, or improve a message."
disable-model-invocation: true
---

# draft-message — Slack & Async Message Drafting

Turn rough thoughts into a clear, well-structured message for Slack, email, or any async channel.

## Arguments

`$ARGUMENTS` contains the draft, bullet points, or context for the message. May also include a Slack thread URL to reply to.

## Process

### 1. Understand Context

From the arguments and conversation, identify:
- **Audience**: Who reads this? (team, managers, cross-functional, specific person)
- **Channel**: Where does this go? (Slack channel, thread reply, DM, email)
- **Intent**: What should the reader do or know after reading?
- **Tone**: Match the user's natural voice — direct, not corporate. If replying to a thread, read it first to match the conversation's register.

If a Slack thread URL is provided, read it to understand the full context before drafting.

### 2. Draft

Rules:
- **Lead with the point.** First sentence = the takeaway or ask.
- **Short paragraphs.** 2-3 sentences max per block.
- **Use Slack formatting.** Bold for emphasis, bullets for lists, `code` for technical terms. No markdown headers in Slack messages.
- **No filler.** Cut "I think", "just wanted to", "hope this helps", "as mentioned". The user's voice is direct.
- **Preserve the user's ideas.** Don't sanitize strong opinions unless asked. Restructure, don't rewrite the substance.
- **Match length to stakes.** Quick reply = 2-3 lines. Announcement = structured with sections. Feedback = organized by theme.

### 3. Present

Show the draft in a code block so it's easy to copy.

Then note in one line: what you changed from their rough version and why.

### 4. Iterate

If the user says "shorter", "more direct", "softer", etc. — adjust without asking clarifying questions. Just produce the new version.
