#!/usr/bin/env bash
# Claude Code subagent status line — one row per subagent, always showing its model
# Input: JSON from stdin ({columns, tasks[]}); output: one {"id","content"} JSON line per task

# Colors: blue=model, green=effort, dim=tokens (same as statusline-command.sh)
jq -c '
  def short_model:
    sub("^.*/"; "") | sub("^(us|eu|global)\\."; "") | sub("^anthropic\\."; "") | sub("^claude-"; "");
  def tokens:
    if . < 1000 then "\(.) tokens"
    else "\((. / 100 | floor) / 10)k tokens" end;

  (.columns // 0) as $cols
  | (.tasks // [])[]
  | (.name // .agentType // "agent") as $name
  | (if .model then (.model | short_model) else "…" end) as $model
  | (if .effort != null then "effort:\(.effort)" else "" end) as $effort
  | ((.tokenCount // 0) | tokens) as $tok
  | (.label // "") as $label
  # Visible length of everything except the label (names, separators, model, effort, tokens)
  | ([$name, $model, $effort, $tok] | map(select(. != "")) | map(length) | add) as $fixed
  | (($effort != "") | if . then 4 else 3 end) as $seps
  | ($cols - $fixed - ($seps * 3) - 3) as $room
  | (if $cols > 0 and ($label | length) > $room
     then (if $room > 1 then $label[0:($room - 1)] + "…" else "…" end)
     else $label end) as $lbl
  | {id: .id,
     content: ($name + " · " + $lbl + " · "
       + "\u001b[34m" + $model + "\u001b[0m"
       + (if $effort != "" then " · \u001b[32m" + $effort + "\u001b[0m" else "" end)
       + " · \u001b[2m" + $tok + "\u001b[0m")}
' 2>/dev/null
exit 0
