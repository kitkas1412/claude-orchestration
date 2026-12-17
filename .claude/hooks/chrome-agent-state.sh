#!/usr/bin/env bash
# Per-agent PostToolUse hook for the chrome-operator agent (matcher mcp__claude-in-chrome__.*). Never blocks (always exit 0).
# Records the state that guard-mcp-chrome.sh reads, in "${TMPDIR:-/tmp}/claude-chrome-guard/<session_id>-<agent_id|main>.json"
# (session_id and agent_id must match [A-Za-z0-9_-], else nothing is written). Acts only for agent_type chrome-operator and
#   tabs_context_mcp: known tabs := the tabs in its output; confirmations := {url, ts=now, consumed=false} per listed tab
#                     (no JSON in the output = no tab group: known tabs and confirmations are cleared);
#   tabs_create_mcp:  adds the tab ids in its output to the known tabs (no JSON = nothing recorded);
#   navigate:         drops the confirmation of tool_input.tabId, or all confirmations if tabId is omitted (output not trusted);
#   tabs_close_mcp:   removes tool_input.tabId from the known tabs and confirmations.
# lockedHost (navigate host lock) and wrote (a write call was allowed) are written only by guard-mcp-chrome.sh; every update
# here keeps both and never resets them. An existing state file that fails validation (including wrote not a boolean) is
# never replaced (fail closed: the mode it may hold must not be lost).
# Output parsing: text from tool_response (string, {content|text}, or [{type:"text",text}] blocks); the first line that parses
# (jq fromjson) as a JSON object with an availableTabs array (for tabs_create_mcp also an integer tabId) is used. The human
# "Tab Context:" text block is never parsed, since page titles appear unescaped there.
# Files: directory mode 700, file mode 600, written atomically (mktemp in the same directory + mv) under a mkdir lock.
# The directory and the state file must not be symlinks and must be owned by the current user.
set -f
export LC_ALL=C
command -v jq >/dev/null 2>&1 || exit 0
INPUT=$(cat)

# Prints "<tool> <key> <tabId|->" when this hook has work to do, nothing otherwise.
INFO=$(printf '%s' "$INPUT" | jq -r '
  if type != "object" or .agent_type != "chrome-operator" or (.tool_name | type) != "string"
     or (.tool_name | startswith("mcp__claude-in-chrome__") | not) then empty
  else (.tool_name | ltrimstr("mcp__claude-in-chrome__")) as $s
  | (.agent_id // "") as $a
  | if ($s | IN("tabs_context_mcp","tabs_create_mcp","navigate","tabs_close_mcp") | not) then empty
    elif (.session_id | type) == "string" and (.session_id | test("\\A[A-Za-z0-9_-]{1,128}\\z"))
         and ($a | type) == "string" and ($a == "" or ($a | test("\\A[A-Za-z0-9_-]{1,128}\\z")))
    then (.tool_input.tabId // null) as $tab
      | $s + " " + .session_id + "-" + (if $a == "" then "main" else $a end) + " "
        + (if ($tab | type) == "number" and $tab == ($tab | floor) and $tab >= 0 and $tab <= 9007199254740991
           then ($tab | tostring) else "-" end)
    else empty end end' 2>/dev/null) || exit 0
[ -n "$INFO" ] || exit 0
set -- $INFO
S=$1 KEY=$2 TAB=$3
case "$KEY" in ''|*[!A-Za-z0-9_-]*) exit 0 ;; esac
case "$TAB" in -) ;; ''|*[!0-9]*) exit 0 ;; esac
NOW=$(date +%s) || exit 0
case "$NOW" in ''|*[!0-9]*) exit 0 ;; esac

T=${TMPDIR:-/tmp}
T=${T%/}
D="$T/claude-chrome-guard"
F="$D/$KEY.json"
L="$D/$KEY.lock"
case "$D" in /*) ;; *) exit 0 ;; esac

# navigate and tabs_close_mcp only remove entries: without a state file there is nothing to do.
case "$S" in navigate|tabs_close_mcp) [ -e "$F" ] || [ -L "$F" ] || exit 0 ;; esac

if [ ! -e "$D" ] && [ ! -L "$D" ]; then mkdir -m 700 "$D" 2>/dev/null || exit 0; fi
[ ! -L "$D" ] && [ -d "$D" ] && [ -O "$D" ] || exit 0
chmod 700 "$D" 2>/dev/null || exit 0
[ -L "$F" ] && exit 0
if [ -e "$F" ]; then [ -f "$F" ] && [ -O "$F" ] || exit 0; fi

i=0
while ! mkdir "$L" 2>/dev/null; do
  [ -L "$L" ] && exit 0
  [ -n "$(find "$L" -maxdepth 0 -type d -mmin +1 2>/dev/null)" ] && rmdir "$L" 2>/dev/null
  i=$((i + 1))
  [ "$i" -ge 30 ] && exit 0
  sleep 0.1
done
trap 'rmdir "$L" 2>/dev/null' EXIT

# An existing file that is not valid state is left alone (the guard then denies): replacing it could drop lockedHost.
ST=null
if [ -f "$F" ]; then
  ST=$(jq -c 'if type == "object" and (.known | type) == "array" and all(.known[]; type == "number" and . == floor)
                 and (.confirm | type) == "object" and all(.confirm[]; type == "object")
                 and ((.lockedHost // null) | . == null or (type == "string" and test("\\A[\\x21-\\x7e]{1,260}\\z")))
                 and ((has("wrote") | not) or (.wrote | type) == "boolean")
              then . else null end' "$F" 2>/dev/null) || exit 0
  [ -n "$ST" ] && [ "$ST" != null ] || exit 0
fi

UPDATE='
def txt:
  if type == "string" then .
  elif type == "array" then [.[] | if type == "string" then . elif type == "object" and .type == "text" and (.text | type) == "string" then .text else empty end] | join("\n")
  elif type == "object" then (if has("content") then (.content | txt) elif (.text | type) == "string" then .text else "" end)
  else "" end;
def tabint: type == "number" and . == floor and . >= 0 and . <= 9007199254740991;
def wanted: type == "object" and ((.availableTabs | type) == "array" or ($s == "tabs_create_mcp" and (.tabId | tabint)));
(if $st == null then {"version":1,"known":[],"confirm":{}} else $st end) as $base
| .tool_response as $r
| (if ($r | type) == "object" and ($r | wanted) then $r
   else [($r | txt) | split("\n")[] | (try fromjson catch null) | select(wanted)] | first end) as $j
| ([if ($j.availableTabs | type) == "array" then $j.availableTabs[] else empty end | select(type == "object" and (.tabId | tabint))]
   + (if $s == "tabs_create_mcp" and ($j.tabId | tabint) then [{"tabId": $j.tabId}] else [] end)) as $tabs
| if $s == "tabs_context_mcp" then
    $base | .known = ($tabs | map(.tabId) | unique)
    | .confirm = ($tabs | map(select(.url | type == "string") | {key: (.tabId | tostring), value: {url: .url, ts: $now, consumed: false}}) | from_entries)
  elif $s == "tabs_create_mcp" then
    if $j == null then empty else $base | .known = ((.known + ($tabs | map(.tabId))) | unique) end
  elif $s == "navigate" then
    if $tab == "-" then $base | .confirm = {} else $base | .confirm |= del(.[$tab]) end
  elif $s == "tabs_close_mcp" then
    if $tab == "-" then empty else ($tab | tonumber) as $n | $base | .known |= map(select(. != $n)) | .confirm |= del(.[$tab]) end
  else empty end'
NEW=$(printf '%s' "$INPUT" | jq -c --arg s "$S" --arg tab "$TAB" --argjson st "$ST" --argjson now "$NOW" "$UPDATE" 2>/dev/null) || exit 0
[ -n "$NEW" ] || exit 0
TMPF=$(mktemp "$D/.state.XXXXXX" 2>/dev/null) || exit 0
if printf '%s\n' "$NEW" > "$TMPF" && chmod 600 "$TMPF" && mv -f "$TMPF" "$F"; then exit 0; fi
rm -f "$TMPF"
exit 0
