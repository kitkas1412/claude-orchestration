#!/usr/bin/env bash
# Global PreToolUse guard for the Claude in Chrome MCP tools (mcp__claude-in-chrome__*), main session AND subagents.
# Exit 2 = block. Requires jq. Intended matcher: mcp__claude-in-chrome__.*
# Who: no agent_type (plain user session) = no decision, all tools keep the extension's own prompts; agent_type other than
# chrome-operator (orchestrator, any other subagent) = every Chrome tool denied; chrome-operator = the policy below.
# chrome-operator: default-deny tool allowlist (browser_batch, file_upload, upload_image, switch_browser,
# list_connected_browsers, select_browser and unknown tools denied), per-tool argument allowlist with type checks.
# State: chrome-agent-state.sh (PostToolUse, chrome-operator frontmatter) records the agent's known tabs and per-tab
# confirmations from tabs_context_mcp output in "${TMPDIR:-/tmp}/claude-chrome-guard/<session_id>-<agent_id|main>.json".
# Every tool with a tabId needs a known tab (missing or malformed state = deny). navigate: http(s) only, no userinfo,
# printable ASCII, <= 2048 chars, authority <= 260 chars, path+query+fragment <= 512 chars, query <= 256 chars; it drops
# the tab's confirmation (all tabs if tabId is omitted).
# Host lock: the first allowed navigate to a non-loopback host (not localhost, 127.0.0.1, [::1]) records it as lockedHost in
# the state file (lowercased host, ":port" kept unless default for the scheme, under the lock); a navigate to a different
# non-loopback host is denied. A non-loopback navigate without valid state is denied.
# Mode split (per agent state file, one run = one mode): reads (read_page, get_page_text, find, read-only computer
# actions, resize_window, tabs_*) are never affected.
#   external mode, once lockedHost is set: every write-gated call and every loopback navigate is denied.
#   loopback write mode, once a write-gated call was allowed (wrote: true, set in the same locked update that consumes the
#   confirmation): every non-loopback navigate is denied. Loopback navigates before any external visit stay allowed.
# Write gate (computer clicks/typing/keys/drag or save_to_disk, form_input, javascript_tool, gif_creator,
# read_console_messages, read_network_requests): no lockedHost, and an unconsumed confirmation for that tab, at most 10 s old
# (and not in the future), whose URL is http(s) on localhost, 127.0.0.1 or [::1]; the allowed call consumes it.
# tabs_close_mcp: known tab only; it removes the tab from state. Fail closed for chrome-operator; never block plain sessions.
# Defense in depth, NOT a sandbox. Residuals: an open redirect on the locked external host itself can still carry data
# read on that host to another site (in the URL of a navigate the guard allows); a click on a loopback page can still
# navigate away before the next check; the state file is protected from same-uid forgery only best-effort (guard-bash,
# guard-write and ownership/mode checks), so a process running as the user can reset lockedHost or wrote.
set -f
export LC_ALL=C
INPUT=$(cat)

# Without jq the caller cannot be identified: block only inputs that carry agent_type at all.
if ! command -v jq >/dev/null 2>&1; then
  case "$INPUT" in *'"agent_type"'*) echo "BLOCKED by guard-mcp-chrome: jq is required" >&2; exit 2 ;; esac
  exit 0
fi

TOOL=$(printf '%s' "$INPUT" | jq -r 'if (.tool_name | type) == "string" then .tool_name else empty end' 2>/dev/null)
deny() {
  echo "BLOCKED by guard-mcp-chrome: $1 (${TOOL:-no tool_name}). Do not retry or work around this. Report it to the orchestrator or ask the user." >&2
  exit 2
}
deny_gate() {
  echo "BLOCKED by guard-mcp-chrome: $1 (${TOOL:-no tool_name}). Call tabs_context_mcp again, check that tab $TAB shows a localhost, 127.0.0.1 or [::1] URL, then make exactly one write call within 10 s. Do not work around this." >&2
  exit 2
}

# skip = not a Chrome tool or plain session; op = chrome-operator; other = any other agent; badtool = agent without a string tool_name.
WHO=$(printf '%s' "$INPUT" | jq -r '
  if type != "object" then "bad"
  else (if .agent_type == null or .agent_type == "" then "plain"
        elif .agent_type == "chrome-operator" then "op" else "other" end) as $who
  | if (.tool_name | type) != "string" then (if $who == "plain" then "skip" else "badtool" end)
    elif (.tool_name | startswith("mcp__claude-in-chrome__")) | not then "skip"
    elif $who == "plain" then "skip"
    else $who end end' 2>/dev/null)
if [ -z "$WHO" ] || [ "$WHO" = bad ]; then
  case "$INPUT" in *'"agent_type"'*) deny "could not parse its JSON input" ;; esac
  exit 0
fi
case "$WHO" in
  skip) exit 0 ;;
  other) deny "only chrome-operator may use Claude in Chrome; delegate browser work to the chrome-operator agent" ;;
  badtool) deny "empty input or no string tool_name" ;;
  op) ;;
  *) deny "could not classify the caller" ;;
esac

S=${TOOL#mcp__claude-in-chrome__}
case "$S" in
  browser_batch|file_upload|upload_image|switch_browser|list_connected_browsers|select_browser) deny "$S is never allowed for chrome-operator" ;;
  tabs_context_mcp|tabs_create_mcp|tabs_close_mcp|navigate|computer|read_page|get_page_text|find|form_input|javascript_tool|\
  gif_creator|read_console_messages|read_network_requests|resize_window) ;;
  *) deny "Claude in Chrome tool is not on the chrome-operator allowlist" ;;
esac

# $spec: per-tool top-level arguments and their rules; $req: required arguments.
# Prints "ok <class> <tabId|-> <host|->" (class: free, read, nav, close, write; host: navigate's host-lock key) or "deny <reason>".
CHECK='
{"tabs_context_mcp":{"createIfEmpty":"bool"},
 "tabs_create_mcp":{},
 "tabs_close_mcp":{"tabId":"tab"},
 "navigate":{"url":"url","tabId":"tab","force":"bool"},
 "read_page":{"tabId":"tab","filter":"filter","depth":"nonneg_int","max_chars":"pos_int","ref_id":"str"},
 "get_page_text":{"tabId":"tab","max_chars":"pos_int"},
 "find":{"query":"str","tabId":"tab"},
 "resize_window":{"width":"pos_int","height":"pos_int","tabId":"tab"},
 "computer":{"action":"computer_action","tabId":"tab","coordinate":"num2","duration":"dur10","modifiers":"str","ref":"str",
   "region":"num4","repeat":"rep100","save_to_disk":"bool","scale":"scale","scroll_amount":"amt10","scroll_direction":"direction",
   "start_coordinate":"num2","text":"str","action_summary":"str"},
 "form_input":{"ref":"str","value":"scalar","tabId":"tab","action_summary":"str"},
 "javascript_tool":{"action":"js_action","text":"str","tabId":"tab"},
 "gif_creator":{"action":"gif_action","tabId":"tab","download":"bool","filename":"gif_name","options":"gif_options"},
 "read_console_messages":{"tabId":"tab","pattern":"str","limit":"pos_int","onlyErrors":"bool","clear":"bool"},
 "read_network_requests":{"tabId":"tab","urlPattern":"str","limit":"pos_int","clear":"bool"}} as $spec
| {"tabs_close_mcp":["tabId"],"navigate":["url"],"read_page":["tabId"],"get_page_text":["tabId"],"find":["query","tabId"],
   "resize_window":["width","height","tabId"],"computer":["action","tabId"],"form_input":["ref","value","tabId"],
   "javascript_tool":["action","text","tabId"],"gif_creator":["action","tabId"],"read_console_messages":["tabId"],
   "read_network_requests":["tabId"]} as $req
| {"quality":"number","showActionLabels":"boolean","showClickIndicators":"boolean","showDragPaths":"boolean",
   "showProgressBar":"boolean","showWatermark":"boolean"} as $gifopt
| def urlparts: capture("\\A(?<s>https?)://(?<a>[^/?#]*)(?<r>[/?#].*)?\\z") // null;
  # Host-lock key of a urlparts match: "loopback", the lowercased host plus ":port" unless default, or null if malformed.
  def hostkey:
    .s as $s
    | ((.a | ascii_downcase | capture("\\A(?<h>\\[[^\\]]*\\]|[^:\\[\\]]+)(?::(?<p>[0-9]{0,5}))?\\z")) // null) as $hp
    | if $hp == null then null
      else (if ($hp.p // "") == "" then null else ($hp.p | tonumber) end) as $n
      | if $n != null and ($n < 1 or $n > 65535) then null
        elif ($hp.h | IN("localhost","127.0.0.1","[::1]")) then "loopback"
        else $hp.h + (if $n == null or ($s == "http" and $n == 80) or ($s == "https" and $n == 443) then "" else ":" + ($n | tostring) end) end end;
  def url_reason:
    if type != "string" then "url must be a string"
    elif length > 2048 then "url is longer than 2048 characters"
    elif test("\\A[\\x21-\\x7e]*\\z") | not then "url contains whitespace, control or non-ASCII characters"
    elif test("\\\\") then "url contains a backslash"
    else urlparts as $m
      | if $m == null then "url must start with lowercase http:// or https://"
        elif ($m.a | length) == 0 then "url has no host"
        elif ($m.a | contains("@")) then "userinfo (@) in the url authority is not allowed"
        elif ($m.a | length) > 260 then "url host and port are longer than 260 characters"
        elif ($m.r // "" | length) > 512 then "url path, query and fragment are longer than 512 characters together"
        elif ((($m.r // "") | capture("\\A[^?#]*\\?(?<q>[^#]*)") // null) | if . == null then 0 else (.q | length) end) > 256
          then "url query is longer than 256 characters"
        elif ($m | hostkey) == null then "url host or port is malformed"
        else null end end;
  def int: type == "number" and . == floor;
  def chk($r):
    if $r == "url" then url_reason
    elif $r == "tab" then (if int and . >= 0 and . <= 9007199254740991 then null else "must be a non-negative integer tab id" end)
    elif $r == "str" then (if type == "string" then null else "must be a string" end)
    elif $r == "bool" then (if type == "boolean" then null else "must be a boolean" end)
    elif $r == "scalar" then (if type == "string" or type == "boolean" or type == "number" then null else "must be a string, boolean or number" end)
    elif $r == "pos_int" then (if int and . > 0 then null else "must be a positive integer" end)
    elif $r == "nonneg_int" then (if int and . >= 0 then null else "must be an integer >= 0" end)
    elif $r == "num2" then (if type == "array" and length == 2 and all(.[]; type == "number") then null else "must be an array of 2 numbers" end)
    elif $r == "num4" then (if type == "array" and length == 4 and all(.[]; type == "number") then null else "must be an array of 4 numbers" end)
    elif $r == "dur10" then (if type == "number" and . >= 0 and . <= 10 then null else "must be a number from 0 to 10" end)
    elif $r == "rep100" then (if int and . >= 1 and . <= 100 then null else "must be an integer from 1 to 100" end)
    elif $r == "amt10" then (if int and . >= 1 and . <= 10 then null else "must be an integer from 1 to 10" end)
    elif $r == "scale" then (if type == "number" and . >= 0.1 and . <= 1 then null else "must be a number from 0.1 to 1" end)
    elif $r == "direction" then (if IN("up","down","left","right") then null else "must be up, down, left or right" end)
    elif $r == "filter" then (if IN("interactive","all") then null else "must be interactive or all" end)
    elif $r == "computer_action" then (if IN("left_click","right_click","type","screenshot","wait","scroll","key","left_click_drag",
        "double_click","triple_click","zoom","scroll_to","hover") then null else "is not a known computer action" end)
    elif $r == "js_action" then (if . == "javascript_exec" then null else "must be javascript_exec" end)
    elif $r == "gif_action" then (if IN("start_recording","stop_recording","export","clear") then null
        else "must be start_recording, stop_recording, export or clear" end)
    elif $r == "gif_name" then (if type == "string" and test("\\A[A-Za-z0-9][A-Za-z0-9._-]{0,99}\\z") and (contains("..") | not) then null
        else "must be a plain file name (letters, digits, . _ -, no ..)" end)
    elif $r == "gif_options" then (if type == "object" and all(to_entries[]; ($gifopt[.key] // null) as $ty | $ty != null and (.value | type) == $ty)
        then null else "must be an object with only quality (number) and show* (boolean) keys" end)
    else "has no rule" end;
  if (.tool_input // {} | type) != "object" then "deny tool_input must be an object"
  else (.tool_input // {}) as $in | $spec[$t] as $s
  | ([$req[$t] // [] | .[] | . as $k | select(($in | has($k)) | not)] | first) as $miss
  | if $miss != null then "deny missing required argument " + $miss
    else ([$in | to_entries[] | .key as $k
        | if ($s | has($k)) | not then "unexpected argument " + ($k | tojson)
          else $s[$k] as $r | (.value | chk($r)) as $why
          | if $why == null then empty else "argument " + $k + " " + $why end end] | first) as $bad
    | if $bad != null then "deny " + $bad
      else (if $t == "tabs_context_mcp" or $t == "tabs_create_mcp" then "free"
            elif $t == "navigate" then "nav"
            elif $t == "tabs_close_mcp" then "close"
            elif $t == "computer" then (if ($in.action | IN("screenshot","wait","scroll","scroll_to","zoom","hover")) and $in.save_to_disk != true
                then "read" else "write" end)
            elif IN($t; "read_page","get_page_text","find","resize_window") then "read"
            else "write" end) as $cls
      | "ok " + $cls + " " + (if $in.tabId == null then "-" else ($in.tabId | tostring) end)
        + " " + (if $cls == "nav" then ($in.url | urlparts | hostkey) else "-" end) end end end'
VERDICT=$(printf '%s' "$INPUT" | jq -r --arg t "$S" "$CHECK" 2>/dev/null) || deny "could not parse its JSON input"
case "$VERDICT" in
  "ok "*) ;;
  "deny "*) deny "${VERDICT#deny }" ;;
  *) deny "argument check failed" ;;
esac
set -- $VERDICT
CLS=$2 TAB=$3 HOSTK=$4
case "$TAB" in -) ;; ''|*[!0-9]*) deny "could not read tabId" ;; esac
case "$CLS" in nav) case "$HOSTK" in ''|-|null) deny "could not read the url host" ;; esac ;; esac
[ "$CLS" = free ] && exit 0

# State location. session_id and agent_id are validated before they become part of a path.
KEY=$(printf '%s' "$INPUT" | jq -r '(.agent_id // "") as $a
  | if (.session_id | type) == "string" and (.session_id | test("\\A[A-Za-z0-9_-]{1,128}\\z"))
       and ($a | type) == "string" and ($a == "" or ($a | test("\\A[A-Za-z0-9_-]{1,128}\\z")))
    then .session_id + "-" + (if $a == "" then "main" else $a end) else "" end' 2>/dev/null) || deny "could not parse its JSON input"
T=${TMPDIR:-/tmp}
T=${T%/}
D="$T/claude-chrome-guard"
F="$D/$KEY.json"
L="$D/$KEY.lock"

# Loopback navigate without tabId and no state yet: nothing to invalidate. A non-loopback navigate always needs state (host lock).
if [ "$CLS" = nav ] && [ "$HOSTK" = loopback ] && [ "$TAB" = - ] && [ ! -e "$F" ] && [ ! -L "$F" ]; then exit 0; fi

[ -n "$KEY" ] || deny "invalid or missing session_id/agent_id, so no tab state can exist; tabs are unknown"
case "$D" in /*) ;; *) deny "TMPDIR is not absolute; tab state cannot be trusted" ;; esac
[ ! -L "$D" ] && [ -d "$D" ] && [ -O "$D" ] || deny "no tab state for this agent (call tabs_context_mcp or tabs_create_mcp first)"
[ -z "$(find "$D" -maxdepth 0 \( -perm -020 -o -perm -002 \) 2>/dev/null)" ] || deny "tab state directory is group or world writable"

LOCKED=0
lock() {
  local i=0
  while ! mkdir "$L" 2>/dev/null; do
    [ -L "$L" ] && return 1
    [ -n "$(find "$L" -maxdepth 0 -type d -mmin +1 2>/dev/null)" ] && rmdir "$L" 2>/dev/null
    i=$((i + 1))
    [ "$i" -ge 30 ] && return 1
    sleep 0.1
  done
  LOCKED=1
  trap 'rmdir "$L" 2>/dev/null' EXIT
}
load_state() {
  [ ! -L "$F" ] && [ -f "$F" ] && [ -O "$F" ] || return 1
  [ -z "$(find "$F" -maxdepth 0 \( -perm -020 -o -perm -002 \) 2>/dev/null)" ] || return 1
  ST=$(jq -c 'if type == "object" and (.known | type) == "array" and all(.known[]; type == "number" and . == floor)
                 and (.confirm | type) == "object" and all(.confirm[]; type == "object")
                 and ((.lockedHost // null) | . == null or (type == "string" and test("\\A[\\x21-\\x7e]{1,260}\\z")))
                 and ((has("wrote") | not) or (.wrote | type) == "boolean")
              then . else error("bad") end' "$F" 2>/dev/null) || return 1
  [ -n "$ST" ]
}
save_state() {
  local tmp
  tmp=$(mktemp "$D/.state.XXXXXX" 2>/dev/null) || return 1
  if printf '%s\n' "$1" > "$tmp" && chmod 600 "$tmp" && mv -f "$tmp" "$F"; then return 0; fi
  rm -f "$tmp"
  return 1
}

if [ "$CLS" != read ]; then lock || deny "could not lock the tab state; try again"; fi
load_state || deny "no valid tab state for this agent (call tabs_context_mcp or tabs_create_mcp first)"

if [ "$TAB" != - ]; then
  KNOWN=$(printf '%s' "$ST" | jq -r --argjson tab "$TAB" 'if any(.known[]; . == $tab) then "y" else "n" end' 2>/dev/null) || deny "could not read the tab state"
  [ "$KNOWN" = y ] || deny "tab $TAB is not a known tab of this agent (only tabs listed by its own tabs_context_mcp or tabs_create_mcp output)"
fi

[ "$CLS" = read ] && exit 0

# Mode split: lockedHost set = external mode (no loopback navigate, no write tools); wrote true = loopback write mode
# (no external navigate). Both fields were validated by load_state.
LH=$(printf '%s' "$ST" | jq -r '.lockedHost // ""' 2>/dev/null) || deny "could not read the tab state"
WR=$(printf '%s' "$ST" | jq -r 'if .wrote == true then "y" else "n" end' 2>/dev/null) || deny "could not read the tab state"
case "$WR" in y|n) ;; *) deny "could not read the tab state" ;; esac

case "$CLS" in
  nav)
    if [ "$HOSTK" = loopback ]; then
      [ -z "$LH" ] || deny "this run visited an external host; loopback navigation is disabled; start a new chrome-operator run for local debugging"
    else
      [ "$WR" = n ] || deny "this run used write tools on loopback; external navigation is disabled; start a new chrome-operator run"
    fi
    # Host lock, decided and recorded in the same locked read-modify-write as the confirmation drop.
    HL=$(printf '%s' "$ST" | jq -r --arg h "$HOSTK" 'if $h == "loopback" or (.lockedHost // null) == $h then "ok"
      elif (.lockedHost // null) == null then "new" else "deny " + .lockedHost end' 2>/dev/null) || deny "could not read the tab state"
    case "$HL" in
      ok|new) ;;
      "deny "*) deny "host lock: this run may only visit ${HL#deny }; start a new chrome-operator run for another site" ;;
      *) deny "could not read the host lock" ;;
    esac
    NEW=$(printf '%s' "$ST" | jq -c --arg k "$TAB" --arg h "$HOSTK" --arg new "$HL" '
      (if $k == "-" then .confirm = {} else .confirm |= del(.[$k]) end)
      | if $new == "new" then .lockedHost = $h else . end' 2>/dev/null) || deny "could not update the tab state"
    save_state "$NEW" || deny "could not update the tab state"
    exit 0 ;;
  close)
    NEW=$(printf '%s' "$ST" | jq -c --argjson tab "$TAB" --arg k "$TAB" '.known |= map(select(. != $tab)) | .confirm |= del(.[$k])' 2>/dev/null) || deny "could not update the tab state"
    save_state "$NEW" || deny "could not update the tab state"
    exit 0 ;;
  write) [ -z "$LH" ] || deny "this run visited external host $LH; write tools are disabled; start a new chrome-operator run for local debugging" ;;
  *) deny "unknown call class" ;;
esac

NOW=$(date +%s) || deny "could not read the clock"
case "$NOW" in ''|*[!0-9]*) deny "could not read the clock" ;; esac
GATE=$(printf '%s' "$ST" | jq -r --arg k "$TAB" --argjson now "$NOW" '
  def url_ok:
    type == "string"
    and ([capture("\\Ahttps?://(?:localhost|127\\.0\\.0\\.1|\\[::1\\])(?::(?<p>[0-9]{1,5}))?(?:[/?#][\\x21-\\x5b\\x5d-\\x7e]*)?\\z")]
         | length == 1 and (.[0].p == null or ((.[0].p | tonumber) as $n | $n >= 1 and $n <= 65535)));
  (.confirm[$k] // null) as $c
  | if $c == null then "no tabs_context_mcp confirmation for this tab"
    elif $c.consumed != false then "the confirmation for this tab was already used by a write call"
    elif ($c.ts | type) != "number" then "the confirmation for this tab has no valid timestamp"
    elif ($c.ts - $now) > 2 then "the confirmation timestamp is in the future"
    elif ($now - $c.ts) > 10 then "the confirmation for this tab is older than 10 s"
    elif ($c.url | url_ok) | not then "the confirmed URL of this tab is not http(s) on localhost, 127.0.0.1 or [::1]"
    else "ok" end' 2>/dev/null) || deny "could not read the tab state"
[ "$GATE" = ok ] || deny_gate "write gate: ${GATE:-confirmation check failed}"
NEW=$(printf '%s' "$ST" | jq -c --arg k "$TAB" '.confirm[$k].consumed = true | .wrote = true' 2>/dev/null) || deny "could not update the tab state"
save_state "$NEW" || deny "could not consume the confirmation"
exit 0
