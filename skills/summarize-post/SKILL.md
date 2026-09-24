---
name: summarize-post
description: "Critically summarize a blog post, article, or long-form content. Extracts key claims, supporting evidence, author's agenda, and gaps."
---

# summarize-post -- Critical Article Summarization

Explain and summarize blog posts, articles, and long-form content with a critical lens.

## Arguments

`$ARGUMENTS` should contain a URL. Optionally, a focus angle can follow the URL.

## Process

1. Fetch the full content using WebFetch.
2. Produce the summary using this structure:

## Output Format

```markdown
## <Title>
**By** <Author> | **Published** <Date> | **Source** <publication/blog name>

### TL;DR
One paragraph (3-5 sentences): core argument, why it matters, author's conclusion.

### Key Claims
Bulleted list of the post's main claims or arguments.

### Supporting Evidence & Examples
What concrete evidence, data, anecdotes, or examples does the author use?

### Author's Agenda
What is the author selling, promoting, or positioning? Name it plainly.

### What's Missing
Bullet any gaps: counterarguments not addressed, assumptions left unexamined.

### Verdict
One line: is this worth reading in full, and for whom?
```

## Principles

- Be direct. Summaries should be shorter than the original.
- Preserve the author's actual claims. Don't soften or editorialize.
- Name the agenda. Everyone writing publicly has one.
- Flag gaps honestly.
- No filler.
