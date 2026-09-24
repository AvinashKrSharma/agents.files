#!/usr/bin/env bash
set -euo pipefail

# Auto-rename a herdr tab based on what the agent in it is working on.
# Uses Haiku via `claude -p` for naming, falls back to keyword heuristic.
#
# Usage: rename-tab.sh <agent-name>
# Called automatically after first prompt to an agent.

AGENT_NAME="${1:?Usage: rename-tab.sh <agent-name>}"
MAX_LEN=12

if [[ "${HERDR_ENV:-}" != "1" ]]; then
  exit 0
fi

AGENT_JSON=$(herdr agent get "$AGENT_NAME" 2>&1) || exit 0
TAB_ID=$(echo "$AGENT_JSON" | python3 -c "import json,sys; print(json.load(sys.stdin)['result']['agent']['tab_id'])" 2>/dev/null) || exit 0

CONTEXT=$(herdr agent read "$AGENT_NAME" --source recent-unwrapped --lines 60 2>&1 | head -c 4000) || exit 0

if [[ -z "$CONTEXT" || ${#CONTEXT} -lt 20 ]]; then
  exit 0
fi

generate_with_haiku() {
  local ctx="$1"
  claude -p \
    --model haiku \
    --no-session-persistence \
    --max-turns 1 \
    "You are a tab labeler. Given this agent session output, generate a short tab label (max $MAX_LEN chars, lowercase, spaces ok) that captures what the session is about. Use complete words — never truncate a word to fit. Prefer concise terms (e.g. 'auth refactor' not 'authentication refactoring'). Reply with ONLY the label, nothing else. No quotes, no explanation.

Session output:
$ctx" 2>/dev/null | tr -d '\n' | head -c "$MAX_LEN"
}

generate_with_heuristic() {
  local ctx="$1"
  echo "$ctx" | python3 -c "
import sys, re
from collections import Counter

text = sys.stdin.read()

# extract likely project/task indicators
patterns = []

# file extensions and paths
for m in re.findall(r'[\w-]+\.(tsx?|jsx?|py|rs|go|rb|java|swift|kt|sql|ya?ml|toml|json|md)', text):
    patterns.append(m)

# common task words near the start
for word in ['fix', 'bug', 'review', 'test', 'build', 'deploy', 'refactor', 'migrate', 'add', 'update', 'create', 'setup', 'config', 'auth', 'api', 'db', 'ui', 'css', 'perf']:
    if re.search(r'\b' + word + r'\b', text, re.I):
        patterns.append(word)

# project names from paths
for m in re.findall(r'~/(?:git|src|projects?)/([a-zA-Z0-9_-]+)', text):
    patterns.append(m.lower()[:8])

# PR numbers
for m in re.findall(r'PR\s*#?(\d+)', text, re.I):
    patterns.append(f'pr-{m}')

# ticket IDs
for m in re.findall(r'[A-Z]{2,6}-\d+', text):
    patterns.append(m.lower())

if not patterns:
    # fallback: most common meaningful words
    words = re.findall(r'\b[a-z]{3,10}\b', text.lower())
    stop = {'the','and','for','that','this','with','from','have','are','was','not','but','been','they','will','would','could','should','into','about','just','like','than','then','when','what','which','where','there','their','some','also','after','before','other','more','only','over','such','make','can','each','very','most','many'}
    words = [w for w in words if w not in stop]
    if words:
        top = Counter(words).most_common(2)
        patterns = [w for w, _ in top]

if patterns:
    # deduplicate preserving order
    seen = set()
    unique = []
    for p in patterns:
        if p not in seen:
            seen.add(p)
            unique.append(p)

    label = ' '.join(unique[:3])[:$MAX_LEN]
    print(label)
else:
    print('')
" 2>/dev/null
}

LABEL=""
LABEL=$(generate_with_haiku "$CONTEXT" 2>/dev/null) || true

if [[ -z "$LABEL" || ${#LABEL} -lt 2 ]]; then
  LABEL=$(generate_with_heuristic "$CONTEXT" 2>/dev/null) || true
fi

if [[ -n "$LABEL" && ${#LABEL} -ge 2 ]]; then
  herdr tab rename "$TAB_ID" "$LABEL" >/dev/null 2>&1 || true
fi
