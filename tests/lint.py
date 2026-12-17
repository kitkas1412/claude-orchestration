#!/usr/bin/env python3
"""Lints agents and skills in this repository. Requires ruby for YAML parsing. Usage: python3 tests/lint.py"""
import json, os, re, subprocess, sys

ROOT = os.path.abspath(sys.argv[1]) if len(sys.argv) > 1 else os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
HOME = os.path.expanduser('~')
TOOLS = {'Agent', 'Read', 'Grep', 'Glob', 'Edit', 'Write', 'Bash', 'WebSearch', 'WebFetch', 'AskUserQuestion', 'SendMessage', 'EnterWorktree', 'ExitWorktree'}
WORKTREE_TOOLS = {'EnterWorktree', 'ExitWorktree'}
SERENA_TOOLS = {'mcp__serena__' + n for n in ('find_symbol', 'find_referencing_symbols', 'get_symbols_overview', 'find_implementations')}
SERENA_AGENTS = {'explorer', 'architect', 'code-reviewer', 'security-auditor', 'debugger', 'implementer', 'test-writer', 'performance-optimizer'}
SERENA_DENIED = (
    'find_declaration', 'get_diagnostics_for_file', 'get_diagnostics_for_symbol', 'restart_language_server',
    'replace_symbol_body', 'insert_after_symbol', 'insert_before_symbol', 'rename_symbol', 'safe_delete_symbol',
    'read_file', 'find_file', 'list_dir', 'search_for_pattern', 'create_text_file', 'replace_content', 'replace_in_files',
    'delete_lines', 'insert_at_line', 'replace_lines', 'execute_shell_command',
    'list_memories', 'read_memory', 'write_memory', 'edit_memory', 'rename_memory', 'delete_memory',
    'onboarding', 'check_onboarding_performed', 'initial_instructions', 'serena_info',
    'activate_project', 'get_current_config', 'open_dashboard', 'remove_project', 'query_project', 'list_queryable_projects', 'serena_repl',
    'jet_brains_move', 'jet_brains_safe_delete', 'jet_brains_rename', 'jet_brains_debug', 'jet_brains_run_inspections', 'jet_brains_list_inspections',
)
SERENA_DENY_PATHS = ('Edit(./.serena/**)', 'Edit(**/.serena/**)')
PLAYWRIGHT_OBSERVE = {'mcp__playwright__' + n for n in (
    'browser_navigate', 'browser_navigate_back', 'browser_tabs', 'browser_snapshot', 'browser_take_screenshot',
    'browser_console_messages', 'browser_network_requests', 'browser_resize', 'browser_wait_for', 'browser_close', 'browser_handle_dialog',
)}
PLAYWRIGHT_INTERACT = {'mcp__playwright__' + n for n in (
    'browser_click', 'browser_hover', 'browser_drag', 'browser_type', 'browser_press_key', 'browser_select_option',
    'browser_fill_form', 'browser_emulate_media',
)}
PLAYWRIGHT_ALLOWED = PLAYWRIGHT_OBSERVE | PLAYWRIGHT_INTERACT
PLAYWRIGHT_AGENTS = {
    'ui-ux-engineer': PLAYWRIGHT_ALLOWED, 'test-writer': PLAYWRIGHT_ALLOWED, 'debugger': PLAYWRIGHT_ALLOWED,
    'code-reviewer': PLAYWRIGHT_OBSERVE,
}
PLAYWRIGHT_DENIED = (
    'browser_evaluate', 'browser_run_code_unsafe', 'browser_run_code', 'browser_file_upload', 'browser_drop', 'browser_find',
    'browser_network_request', 'browser_get_config', 'browser_install', 'browser_pdf_save', 'browser_annotate', 'browser_highlight',
    'browser_hide_highlight', 'browser_resume', 'browser_mouse_click_xy', 'browser_mouse_down', 'browser_mouse_drag_xy',
    'browser_mouse_move_xy', 'browser_mouse_up', 'browser_mouse_wheel', 'browser_start_tracing', 'browser_stop_tracing',
    'browser_start_recording', 'browser_stop_recording', 'browser_start_video', 'browser_stop_video', 'browser_video_chapter',
    'browser_video_hide_actions', 'browser_video_show_actions', 'browser_route', 'browser_route_list', 'browser_unroute',
    'browser_network_state_set', 'browser_storage_state', 'browser_set_storage_state',
    'browser_cookie_get', 'browser_cookie_list', 'browser_cookie_set', 'browser_cookie_delete', 'browser_cookie_clear',
    'browser_localstorage_get', 'browser_localstorage_list', 'browser_localstorage_set', 'browser_localstorage_delete', 'browser_localstorage_clear',
    'browser_sessionstorage_get', 'browser_sessionstorage_list', 'browser_sessionstorage_set', 'browser_sessionstorage_delete', 'browser_sessionstorage_clear',
    'browser_generate_locator', 'browser_verify_element_visible', 'browser_verify_list_visible', 'browser_verify_text_visible', 'browser_verify_value',
)
PLAYWRIGHT_MATCHER = 'mcp__.*([Pp][Ll][Aa][Yy][Ww][Rr][Ii][Gg][Hh][Tt]|__browser_).*'
CONTEXT7_TOOLS = {'mcp__context7__resolve-library-id', 'mcp__context7__query-docs'}
CONTEXT7_AGENTS = {'researcher'}
CONTEXT7_MATCHER = 'mcp__.*[Cc][Oo][Nn][Tt][Ee][Xx][Tt]7.*'
FIGMA_TOOLS = {'mcp__figma__' + n for n in (
    'create_session', 'whoami', 'get_metadata', 'get_design_context', 'get_screenshot', 'get_variable_defs',
    'search_design_system', 'get_libraries', 'get_code_connect_map', 'create_new_file', 'use_figma',
)}
FIGMA_REVIEW_TOOLS = {'mcp__figma__' + n for n in ('create_session', 'get_screenshot', 'get_metadata')}
FIGMA_UI_AGENT_TOOLS = FIGMA_TOOLS | {'ReadMcpResourceTool'}
FIGMA_AGENTS = {'ui-ux-engineer': FIGMA_UI_AGENT_TOOLS, 'code-reviewer': FIGMA_REVIEW_TOOLS}
FIGMA_DENIED = ('mcp__figma__generate_image', 'mcp__figma__generate_vector_illustration')
FIGMA_DENIED_PREFIX = 'mcp__figma__weave_'
FIGMA_MATCHER = 'mcp__.*[Ff][Ii][Gg][Mm][Aa].*'
RESOURCE_MATCHER = 'ReadMcpResourceTool'
WEB_TOOLS = {'mcp__fetch__fetch', 'mcp__firecrawl__firecrawl_scrape', 'mcp__firecrawl__firecrawl_map'} | {'mcp__playwright-web__' + n for n in (
    'browser_navigate', 'browser_navigate_back', 'browser_snapshot', 'browser_wait_for', 'browser_click', 'browser_press_key',
    'browser_network_requests', 'browser_tabs', 'browser_handle_dialog', 'browser_close',
)}
WEB_AGENTS = {'web-scraper': WEB_TOOLS}
WEB_DENIED = ('mcp__firecrawl__firecrawl_crawl', 'mcp__firecrawl__firecrawl_extract')
WEB_MATCHER = 'mcp__(.*([Ff][Ii][Rr][Ee][Cc][Rr][Aa][Ww][Ll]|[Pp][Ll][Aa][Yy][Ww][Rr][Ii][Gg][Hh][Tt]-[Ww][Ee][Bb]).*|[Ff][Ee][Tt][Cc][Hh]__.*)'
CHROME_TOOLS = {'mcp__claude-in-chrome__' + n for n in (
    'tabs_context_mcp', 'tabs_create_mcp', 'tabs_close_mcp', 'navigate', 'computer', 'read_page', 'get_page_text', 'find',
    'form_input', 'javascript_tool', 'read_console_messages', 'read_network_requests', 'gif_creator', 'resize_window',
)}
CHROME_AGENTS = {'chrome-operator': CHROME_TOOLS}
CHROME_MATCHER = 'mcp__claude-in-chrome__.*'
CHROME_FORBIDDEN_TOOLS = ('Bash', 'Read', 'Write', 'Edit', 'Grep', 'Glob', 'MultiEdit', 'NotebookEdit')
MODELS = {'haiku', 'sonnet', 'opus'}
EFFORTS = {'low', 'medium', 'high', 'xhigh', 'max'}
errors, warnings = [], []


def parse(path):
    text = open(path, encoding='utf-8').read()
    m = re.match(r'^---\n(.*?)\n---\n?(.*)$', text, re.S)
    if not m:
        errors.append('%s: no frontmatter' % path)
        return None, text
    ruby = 'require "yaml"; require "json"; puts JSON.generate(YAML.safe_load(STDIN.read))'
    r = subprocess.run(['ruby', '-e', ruby], input=m.group(1), capture_output=True, text=True)
    if r.returncode != 0:
        errors.append('%s: invalid YAML: %s' % (path, r.stderr.strip()[:160]))
        return None, m.group(2)
    return json.loads(r.stdout), m.group(2)


def skill_exists(name):
    return os.path.isfile('%s/skills/%s/SKILL.md' % (ROOT, name)) or os.path.isfile('%s/third_party/skills/%s/SKILL.md' % (ROOT, name))


agents = sorted(f for f in os.listdir(ROOT + '/agents') if f.endswith('.md'))
for f in agents:
    p = '%s/agents/%s' % (ROOT, f)
    d, body = parse(p)
    if d is None:
        continue
    if d.get('name') != f[:-3] or not re.fullmatch(r'[a-z0-9]+(-[a-z0-9]+)*', str(d.get('name'))):
        errors.append('%s: bad name' % f)
    if d.get('model') not in MODELS:
        errors.append('%s: model must be pinned' % f)
    if 'effort' in d and d['effort'] not in EFFORTS:
        errors.append('%s: invalid effort %s' % (f, d['effort']))
    desc = d.get('description', '')
    if f != 'orchestrator.md' and not ('Use ' in desc and 'Does NOT' in desc):
        errors.append('%s: description lacks Use/Does NOT' % f)
    if len(desc) > 400:
        warnings.append('%s: long description (%d)' % (f, len(desc)))
    listed = [x.strip() for x in str(d.get('tools', '')).split(',')]
    if f[:-3] in SERENA_AGENTS:
        for t in sorted(SERENA_TOOLS - set(listed)):
            errors.append('%s: missing tool %s' % (f, t))
    pw = {t for t in listed if t.startswith('mcp__playwright__')}
    if pw != PLAYWRIGHT_AGENTS.get(f[:-3], set()):
        errors.append('%s: Playwright tools must be exactly %s' % (f, 'the agent set' if f[:-3] in PLAYWRIGHT_AGENTS else 'none (not a browser agent)'))
    c7 = {t for t in listed if t.startswith('mcp__context7')}
    if c7 != (CONTEXT7_TOOLS if f[:-3] in CONTEXT7_AGENTS else set()):
        errors.append('%s: Context7 tools must be exactly %s' % (f, 'the two Context7 tools' if f[:-3] in CONTEXT7_AGENTS else 'none (researcher only)'))
    fg = {t for t in listed if t.startswith('mcp__figma') or t == 'ReadMcpResourceTool'}
    want_fg = FIGMA_AGENTS.get(f[:-3], set())
    for t in sorted(want_fg - fg):
        errors.append('%s: missing Figma tool %s' % (f, t))
    for t in sorted(fg - want_fg):
        errors.append('%s: Figma tool %s not allowed (only %s)' % (f, t, ', '.join(sorted(FIGMA_AGENTS))))
    for t in listed:
        if t in FIGMA_DENIED or t.startswith(FIGMA_DENIED_PREFIX):
            errors.append('%s: denied Figma tool %s' % (f, t))
    web = {t for t in listed if t.startswith(('mcp__fetch__', 'mcp__playwright-web__', 'mcp__firecrawl__'))}
    if web != WEB_AGENTS.get(f[:-3], set()):
        errors.append('%s: web tools must be exactly %s' % (f, 'the web-scraper set' if f[:-3] in WEB_AGENTS else 'none (web-scraper only)'))
    chrome = {t for t in listed if t.startswith('mcp__claude-in-chrome__')}
    if chrome != CHROME_AGENTS.get(f[:-3], set()):
        errors.append('%s: Claude in Chrome tools must be exactly %s' % (f, 'the chrome-operator set' if f[:-3] in CHROME_AGENTS else 'none (chrome-operator only)'))
    if 'mcpServers' in d:
        errors.append('%s: mcpServers frontmatter is not allowed' % f)
    for t in listed:
        if t in PLAYWRIGHT_ALLOWED or t in CONTEXT7_TOOLS or t in FIGMA_TOOLS or t in WEB_TOOLS or t in CHROME_TOOLS or t == 'ReadMcpResourceTool':
            pass
        elif t in SERENA_TOOLS:
            if f[:-3] not in SERENA_AGENTS:
                errors.append('%s: Serena tools are only for the read-only code agents' % f)
        elif t not in TOOLS:
            errors.append('%s: unknown tool %s' % (f, t))
        elif t in WORKTREE_TOOLS and f != 'orchestrator.md':
            errors.append('%s: %s is orchestrator-only' % (f, t))
    if f != 'orchestrator.md' and any(t.split('(')[0].strip() in ('Agent', 'Task') for t in listed):
        errors.append('%s: Agent tool is orchestrator-only (subagents must not spawn subagents)' % f)
    if f == 'orchestrator.md':
        have = [x.strip() for x in str(d.get('tools', '')).split(',')]
        for t in sorted(WORKTREE_TOOLS):
            if t not in have:
                errors.append('%s: missing tool %s' % (f, t))
    if f == 'release-manager.md' and 'WORKTREE-CHECK' not in body:
        errors.append('%s: missing WORKTREE-CHECK mode' % f)
    if f == 'release-manager.md':
        m = re.search(r"CONVENTIONAL_BRANCH_RE='([^']*)'", open(ROOT + '/hooks/git-publish.sh', encoding='utf-8').read())
        if not m or '`%s`' % m.group(1) not in body:
            errors.append('%s: branch regex differs from CONVENTIONAL_BRANCH_RE in hooks/git-publish.sh' % f)
    for s in d.get('skills') or []:
        if not skill_exists(s):
            errors.append('%s: missing skill %s' % (f, s))
    for ev in (d.get('hooks') or {}).values():
        for group in ev:
            for h in group.get('hooks', []):
                name = os.path.basename(h['command'])
                if not os.path.isfile('%s/hooks/%s' % (ROOT, name)):
                    errors.append('%s: missing hook %s' % (f, name))
    registers_aws = any(h.get('command', '').endswith('/aws-agent-bash.sh') for ev in (d.get('hooks') or {}).values() for group in ev for h in group.get('hooks', []))
    if f == 'aws-engineer.md':
        if not any(group.get('matcher') == 'Bash' and any(h.get('command', '').endswith('/aws-agent-bash.sh') for h in group.get('hooks', [])) for group in (d.get('hooks') or {}).get('PreToolUse', [])):
            errors.append('%s: frontmatter hooks must register aws-agent-bash.sh as a PreToolUse hook with matcher Bash' % f)
        aws_tools = [t.strip() for t in str(d.get('tools') or '').split(',') if t.strip()]
        if not aws_tools or any(t in ('Edit', 'Write', 'NotebookEdit', 'MultiEdit') for t in aws_tools):
            errors.append('%s: tools must be an explicit list without Edit, Write, NotebookEdit or MultiEdit' % f)
    elif registers_aws:
        errors.append('%s: aws-agent-bash.sh is only for aws-engineer' % f)
    registers_scrape = any(h.get('command', '').endswith('/scrape-agent-write.sh') for ev in (d.get('hooks') or {}).values() for group in ev for h in group.get('hooks', []))
    if f == 'web-scraper.md':
        if not any(group.get('matcher') == 'Write' and any(h.get('command', '').endswith('/scrape-agent-write.sh') for h in group.get('hooks', [])) for group in (d.get('hooks') or {}).get('PreToolUse', [])):
            errors.append('%s: frontmatter hooks must register scrape-agent-write.sh as a PreToolUse hook with matcher Write' % f)
        if any(t in ('Read', 'Grep', 'Glob', 'Bash', 'Edit', 'MultiEdit', 'NotebookEdit') for t in listed):
            errors.append('%s: tools must not include Read, Grep, Glob, Bash, Edit, MultiEdit or NotebookEdit' % f)
    elif registers_scrape:
        errors.append('%s: scrape-agent-write.sh is only for web-scraper' % f)
    registers_chrome = any(h.get('command', '').endswith('/chrome-agent-state.sh') for ev in (d.get('hooks') or {}).values() for group in ev for h in group.get('hooks', []))
    if f == 'chrome-operator.md':
        if not any(group.get('matcher') == CHROME_MATCHER and any(h.get('command', '').endswith('/chrome-agent-state.sh') for h in group.get('hooks', [])) for group in (d.get('hooks') or {}).get('PostToolUse', [])):
            errors.append('%s: frontmatter hooks must register chrome-agent-state.sh as a PostToolUse hook with matcher %s' % (f, CHROME_MATCHER))
        if not listed or any(t in CHROME_FORBIDDEN_TOOLS for t in listed):
            errors.append('%s: tools must be an explicit list without %s' % (f, ', '.join(CHROME_FORBIDDEN_TOOLS)))
        for t in listed:
            if t not in CHROME_TOOLS:
                errors.append('%s: tool %s is not a Claude in Chrome tool (chrome-operator holds only those)' % (f, t))
    elif registers_chrome:
        errors.append('%s: chrome-agent-state.sh is only for chrome-operator' % f)
    if f != 'orchestrator.md' and 'Final report' not in body:
        errors.append('%s: no output contract' % f)

for sf in ('settings.managed.json', 'project/settings.project.json'):
    sp = '%s/%s' % (ROOT, sf)
    if not os.path.isfile(sp):
        continue
    deny = json.load(open(sp, encoding='utf-8')).get('permissions', {}).get('deny', [])
    for n in SERENA_DENIED:
        if 'mcp__serena__' + n not in deny:
            errors.append('%s: deny list lacks mcp__serena__%s' % (sf, n))
    for p in SERENA_DENY_PATHS:
        if p not in deny:
            errors.append('%s: deny list lacks %s' % (sf, p))
    for d in deny:
        if d.startswith('Write('):
            errors.append('%s: redundant %s (Edit(...) covers Write; use Edit)' % (sf, d))
    for n in PLAYWRIGHT_DENIED:
        if 'mcp__playwright__' + n not in deny:
            errors.append('%s: deny list lacks mcp__playwright__%s' % (sf, n))
    if 'mcp__playwright' in deny or 'mcp__playwright__*' in deny:
        errors.append('%s: must not deny the whole playwright server' % sf)
    for t in sorted(PLAYWRIGHT_ALLOWED & set(deny)):
        errors.append('%s: denies allowed tool %s' % (sf, t))
    if sf == 'settings.managed.json':
        for n in PLAYWRIGHT_DENIED:
            if 'mcp__playwright-web__' + n not in deny:
                errors.append('%s: deny list lacks mcp__playwright-web__%s' % (sf, n))
        for t in WEB_DENIED:
            if t not in deny:
                errors.append('%s: deny list lacks %s' % (sf, t))
        for t in sorted(WEB_TOOLS & set(deny)):
            errors.append('%s: denies allowed tool %s' % (sf, t))
    if 'mcp__serena' in deny or 'mcp__serena__*' in deny:
        errors.append('%s: must not deny the whole serena server' % sf)
    for t in sorted(SERENA_TOOLS & set(deny)):
        errors.append('%s: denies allowed tool %s' % (sf, t))

sp = ROOT + '/settings.managed.json'
if os.path.isfile(sp):
    pre = json.load(open(sp, encoding='utf-8')).get('hooks', {}).get('PreToolUse', [])
    if not any(g.get('matcher') == 'mcp__.*[Ss][Ee][Rr][Ee][Nn][Aa].*' and any(h.get('command', '').endswith('/guard-mcp-serena.sh') for h in g.get('hooks', [])) for g in pre):
        errors.append('settings.managed.json: guard-mcp-serena.sh not registered with matcher mcp__.*[Ss][Ee][Rr][Ee][Nn][Aa].*')
    if not any(g.get('matcher') == PLAYWRIGHT_MATCHER and any(h.get('command', '').endswith('/guard-mcp-playwright.sh') for h in g.get('hooks', [])) for g in pre):
        errors.append('settings.managed.json: guard-mcp-playwright.sh not registered with matcher ' + PLAYWRIGHT_MATCHER)
    if not any(g.get('matcher') == CONTEXT7_MATCHER and any(h.get('command', '').endswith('/guard-mcp-context7.sh') for h in g.get('hooks', [])) for g in pre):
        errors.append('settings.managed.json: guard-mcp-context7.sh not registered with matcher ' + CONTEXT7_MATCHER)
    for mt in (FIGMA_MATCHER, RESOURCE_MATCHER):
        if not any(g.get('matcher') == mt and any(h.get('command', '').endswith('/guard-mcp-figma.sh') for h in g.get('hooks', [])) for g in pre):
            errors.append('settings.managed.json: guard-mcp-figma.sh not registered with matcher ' + mt)
    if not any(g.get('matcher') == CHROME_MATCHER and any(h.get('command', '').endswith('/guard-mcp-chrome.sh') for h in g.get('hooks', [])) for g in pre):
        errors.append('settings.managed.json: guard-mcp-chrome.sh not registered with matcher ' + CHROME_MATCHER)
    if not any(g.get('matcher') == WEB_MATCHER and any(h.get('command', '').endswith('/guard-mcp-web.sh') for h in g.get('hooks', [])) for g in pre):
        errors.append('settings.managed.json: guard-mcp-web.sh not registered with matcher ' + WEB_MATCHER + ' (guard-mcp-playwright.sh relies on it for playwright-web)')
    aws_idx = [i for i, g in enumerate(pre) if g.get('matcher') == 'Bash' and any(h.get('command', '').endswith('/guard-aws.sh') for h in g.get('hooks', []))]
    if not aws_idx:
        errors.append('settings.managed.json: guard-aws.sh not registered with matcher Bash')
    elif aws_idx[0] >= len(pre) - 1:
        errors.append('settings.managed.json: guard-aws.sh must come before filter-test-output.sh (which stays last)')
    if not pre or not any(h.get('command', '').endswith('/filter-test-output.sh') for h in pre[-1].get('hooks', [])):
        errors.append('settings.managed.json: filter-test-output.sh must be the last PreToolUse entry')
hp = ROOT + '/hooks/guard-aws.sh'
if not os.path.isfile(hp):
    errors.append('hooks/guard-aws.sh missing')
else:
    m = re.search(r"^AWS_AGENT_PROFILE='([^']*)'", open(hp, encoding='utf-8').read(), re.M)
    if not m:
        errors.append("hooks/guard-aws.sh: no line AWS_AGENT_PROFILE='<profile>'")
    else:
        for rel in ('agents/aws-engineer.md', 'skills/aws-safe-ops/SKILL.md'):
            ap = '%s/%s' % (ROOT, rel)
            if not os.path.isfile(ap):
                errors.append('%s missing' % rel)
            elif '`%s`' % m.group(1) not in open(ap, encoding='utf-8').read():
                errors.append('%s: profile differs from AWS_AGENT_PROFILE in hooks/guard-aws.sh (expected `%s`)' % (rel, m.group(1)))
if not os.path.isfile(ROOT + '/hooks/aws-agent-bash.sh'):
    errors.append('hooks/aws-agent-bash.sh missing')
hp = ROOT + '/hooks/guard-mcp-serena.sh'
if not os.path.isfile(hp):
    errors.append('hooks/guard-mcp-serena.sh missing')
else:
    m = re.search(r'^case "\$\{TOOL#mcp__serena__\}" in\n\s*([a-z_|]+)\) ;;', open(hp, encoding='utf-8').read(), re.M)
    if not m or {'mcp__serena__' + n for n in m.group(1).split('|')} != SERENA_TOOLS:
        errors.append('hooks/guard-mcp-serena.sh: allowlist differs from SERENA_TOOLS')
hp = ROOT + '/hooks/guard-mcp-playwright.sh'
if not os.path.isfile(hp):
    errors.append('hooks/guard-mcp-playwright.sh missing')
else:
    m = re.search(r'^case "\$\{TOOL#mcp__playwright__\}" in\n\s*([a-z_|]+)\) ;;', open(hp, encoding='utf-8').read(), re.M)
    if not m or {'mcp__playwright__' + n for n in m.group(1).split('|')} != PLAYWRIGHT_ALLOWED:
        errors.append('hooks/guard-mcp-playwright.sh: allowlist differs from PLAYWRIGHT_OBSERVE | PLAYWRIGHT_INTERACT')
hp = ROOT + '/hooks/guard-mcp-context7.sh'
if not os.path.isfile(hp):
    errors.append('hooks/guard-mcp-context7.sh missing')
else:
    m = re.search(r'^case "\$\{TOOL#mcp__context7__\}" in\n\s*([a-z_|-]+)\) ;;', open(hp, encoding='utf-8').read(), re.M)
    if not m or {'mcp__context7__' + n for n in m.group(1).split('|')} != CONTEXT7_TOOLS:
        errors.append('hooks/guard-mcp-context7.sh: allowlist differs from CONTEXT7_TOOLS')
hp = ROOT + '/hooks/guard-mcp-figma.sh'
if not os.path.isfile(hp):
    errors.append('hooks/guard-mcp-figma.sh missing')
else:
    m = re.search(r'^case "\$\{TOOL#mcp__figma__\}" in\n\s*([a-z_|-]+)\) ;;', open(hp, encoding='utf-8').read(), re.M)
    if not m or {'mcp__figma__' + n for n in m.group(1).split('|')} != FIGMA_TOOLS:
        errors.append('hooks/guard-mcp-figma.sh: allowlist differs from FIGMA_TOOLS')
hp = ROOT + '/hooks/guard-mcp-web.sh'
if not os.path.isfile(hp):
    errors.append('hooks/guard-mcp-web.sh missing')
else:
    m = re.search(r'^case "\$TOOL" in\n(.*?)^\s*\*\)', open(hp, encoding='utf-8').read(), re.M | re.S)
    if not m or set(re.findall(r'mcp__[\w-]+', m.group(1))) != WEB_TOOLS:
        errors.append('hooks/guard-mcp-web.sh: allowlist differs from WEB_TOOLS')
if not os.path.isfile(ROOT + '/hooks/scrape-agent-write.sh'):
    errors.append('hooks/scrape-agent-write.sh missing')
for hn in ('guard-mcp-chrome.sh', 'chrome-agent-state.sh'):
    if not os.path.isfile('%s/hooks/%s' % (ROOT, hn)):
        errors.append('hooks/%s missing' % hn)
hp = ROOT + '/hooks/guard-mcp-chrome.sh'
if os.path.isfile(hp):
    m = re.search(r'^case "\$S" in\n.*?^\s*(tabs_context_mcp\|[a-z_|]+)\)\s*;;', re.sub(r'\|\\\n\s*', '|', open(hp, encoding='utf-8').read()), re.M | re.S)
    if not m or {'mcp__claude-in-chrome__' + n for n in m.group(1).split('|')} != CHROME_TOOLS:
        errors.append('hooks/guard-mcp-chrome.sh: allowlist differs from CHROME_TOOLS')
    sp = ROOT + '/settings.managed.json'
    registered = os.path.isfile(sp) and any(
        g.get('matcher') == CHROME_MATCHER and any(h.get('command', '').endswith('/guard-mcp-chrome.sh') for h in g.get('hooks', []))
        for g in json.load(open(sp, encoding='utf-8')).get('hooks', {}).get('PreToolUse', []))
    pwp = ROOT + '/hooks/guard-mcp-playwright.sh'
    carve = os.path.isfile(pwp) and re.search(r'^case "\$TOOL" in mcp__claude-in-chrome__\*\) exit 0 ;; esac', open(pwp, encoding='utf-8').read(), re.M)
    if carve and not registered:
        errors.append('hooks/guard-mcp-playwright.sh: carves out mcp__claude-in-chrome__* but guard-mcp-chrome.sh is not registered globally with matcher ' + CHROME_MATCHER)
    if registered and not carve:
        errors.append('hooks/guard-mcp-playwright.sh: lacks the mcp__claude-in-chrome__* carve-out (the __browser_ matcher would deny browser_batch before guard-mcp-chrome.sh judges it)')

skills = sorted(os.listdir(ROOT + '/skills'))
for s in skills:
    p = '%s/skills/%s/SKILL.md' % (ROOT, s)
    if not os.path.isfile(p):
        errors.append('%s: SKILL.md missing' % s)
        continue
    d, body = parse(p)
    if d is None:
        continue
    if d.get('name') != s or len(s) > 64 or not re.fullmatch(r'[a-z0-9]+(-[a-z0-9]+)*', s):
        errors.append('%s: bad name' % s)
    if not 0 < len(d.get('description', '')) <= 1024:
        errors.append('%s: description length' % s)
    lines = len(body.splitlines())
    if lines >= 500:
        errors.append('%s: body too long (%d)' % (s, lines))
    if lines > 120:
        warnings.append('%s: over preload budget (%d lines)' % (s, lines))
    for section in ('## When to use', '## Procedure', '## Checklist', '## Examples', '## Anti-patterns'):
        if section not in body:
            errors.append('%s: missing section %s' % (s, section))
    if 'Last reviewed' not in body:
        errors.append('%s: no version note' % s)
    for ref in re.findall(r'~/\.claude/skills/([\w./-]+\.md)', body):
        if not os.path.isfile('%s/skills/%s' % (ROOT, ref)):
            errors.append('%s: broken reference %s' % (s, ref))

print('agents: %d, skills: %d' % (len(agents), len(skills)))
for w in warnings:
    print('WARN  ' + w)
for e in errors:
    print('ERROR ' + e)
print('RESULT: %d errors, %d warnings' % (len(errors), len(warnings)))
sys.exit(1 if errors else 0)
