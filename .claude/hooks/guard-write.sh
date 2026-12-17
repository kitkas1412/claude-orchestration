#!/usr/bin/env bash
# Global PreToolUse guard for Edit/Write/NotebookEdit. Exit 2 = block. Requires jq.
set -f
command -v jq >/dev/null 2>&1 || { echo "BLOCKED: jq is required by guard-write" >&2; exit 2; }
INPUT=$(cat)
P=$(printf '%s' "$INPUT" | jq -r '.tool_input.file_path // .tool_input.notebook_path // empty') || { echo "BLOCKED: guard-write could not parse its JSON input" >&2; exit 2; }
[ -z "$P" ] && exit 0

deny() {
  echo "BLOCKED by guard-write: $1 ($P). Do not work around this. Report it to the orchestrator; the user must make this change manually." >&2
  exit 2
}
lower() { printf '%s' "$1" | tr '[:upper:]' '[:lower:]'; }
# Match case-insensitively (default macOS filesystem) and after removing "." and ".." segments.
NORM=$(lower "$P" | sed -e 's#//*#/#g' -e ':a' -e 's#/\./#/#' -e 'ta' -e ':b' -e 's#/[^/][^/]*/\.\./#/#' -e 'tb')
H=$(lower "$HOME")
CLEAN=$(printf '%s' "$NORM" | sed -E 's/\.env\.(example|sample|template|dist)$/ALLOWED/')

case "$CLEAN" in
  .env|.env.*|*/.env|*/.env.*)                          deny "secret env file" ;;
  .git/*|*/.git/*)                                      deny ".git internals" ;;
  */.ssh/*|*/.aws/*|*/.gnupg/*|*/.kube/*)               deny "credential directory" ;;
  *.pem|*/id_rsa*|*/id_ed25519*|*/.npmrc|*/.netrc|*/.pypirc) deny "credential file" ;;
  */.claude/settings*.json|*/.claude/hooks/*|*/.claude/rules/*|*/.claude/agents/*) deny "guard-rail configuration is protected" ;;
  */.claude/git-publish.registry)                       deny "git-publish registry is protected; use git-publish.sh in your own terminal" ;;
  */.config/claude-scrape/*)                            deny "scraper login storage state is protected; manage it manually" ;;
  claude-chrome-guard|claude-chrome-guard/*|*/claude-chrome-guard|*/claude-chrome-guard/*)
                                                        deny "Claude in Chrome guard state is protected; only the chrome hooks write it" ;;
  "$H"/.gitconfig|"$H"/.config/git/config)              deny "global git configuration is protected" ;;
  "$H"/.claude.json|.mcp.json|*/.mcp.json)              deny "MCP server configuration is protected; edit it manually" ;;
  "$H"/.claude/agents/*|"$H"/.claude/claude.md|"$H"/.claude/skills/*) deny "user-level agent configuration is protected; edit it manually" ;;
  # shell startup files run on every Bash call; jq, fish and launchd load code from these paths
  .zshenv|.zprofile|.zshrc|.zlogin|.zlogout|.bashrc|.bash_profile|.bash_login|.profile|.inputrc|\
  */.zshenv|*/.zprofile|*/.zshrc|*/.zlogin|*/.zlogout|*/.bashrc|*/.bash_profile|*/.bash_login|*/.profile|*/.inputrc)
                                                        deny "shell startup file is protected; edit it manually" ;;
  "$H"/.jq|"$H"/.jq/*|*/.config/fish/*|*/library/launchagents/*) deny "startup or auto-run configuration is protected; edit it manually" ;;
esac
exit 0
