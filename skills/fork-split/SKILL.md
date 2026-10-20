---
name: fork-split
description: Fork the current Claude session into a new herdr right split, leaving this pane untouched
disable-model-invocation: true
---
!`SID=$(herdr pane current | jq -r .result.pane.agent_session.value) && NEW=$(herdr pane split --current --direction right --no-focus | jq -r .result.pane.pane_id) && herdr pane run "$NEW" claude --resume "$SID" --fork-session && echo "forked $SID -> pane $NEW"`

Reply only with the line above. Do nothing else.
