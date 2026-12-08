" claude.vim - ask Claude about your code from Vim / Neovim
" https://github.com/oskbt/claude.vim
" License: MIT (see LICENSE)
"
" No Python. The claude command (Claude Code) or curl runs as an asynchronous job, and
" the answer is appended to a response buffer as it arrives, so you can keep editing
" while you wait. :ClaudeStop interrupts it.
" Works on Vim 8.2+ and Neovim 0.5+ (job_start / jobstart differences are handled here).
"
" See README.md for the full list of settings and commands.

scriptencoding utf-8

if exists('g:loaded_claude_vim')
  finish
endif
let g:loaded_claude_vim = 1

" ===== Settings (defaults) =====
let g:claude_backend      = get(g:, 'claude_backend', 'cli')   " 'cli' (Claude Code) or 'api' (curl)
let g:claude_cli          = get(g:, 'claude_cli', '')          " full path to claude; '' = PATH and ~/.local/bin
let g:claude_curl         = get(g:, 'claude_curl', '')         " ('api') full path to curl; '' = PATH
let g:claude_ant          = get(g:, 'claude_ant', '')          " ('api') full path to ant; '' = PATH
let g:claude_model        = get(g:, 'claude_model', 'claude-opus-5-5')
let g:claude_max_tokens   = get(g:, 'claude_max_tokens', 64000)  " 'api' only
let g:claude_workspace_id = get(g:, 'claude_workspace_id', '')   " 'api' with an API key only
let g:claude_lang         = get(g:, 'claude_lang', '')         " language of the answers, e.g. 'japanese'
let g:claude_effort       = get(g:, 'claude_effort', '')       " '' = model default; low / medium / high / xhigh / max
let g:claude_fallbacks    = get(g:, 'claude_fallbacks', 1)     " ('api') retry on another model after a safety refusal
let g:claude_ui_lang      = get(g:, 'claude_ui_lang', '')      " 'en' / 'ja'; '' = from v:lang
let g:claude_help_placement = get(g:, 'claude_help_placement', 'cmd')  " (Vim) 'cmd' or 'right'

" ===== Messages =====
let s:messages = {
      \ 'en': {
      \   'help': [
      \     '1. ask                     : ask anything',
      \     '2. explain_source          : explain what the code does',
      \     '3. miss_check              : review the code and point out mistakes or doubts',
      \     '4. fix                     : fix bugs or broken code with minimal changes',
      \     '5. rewrite                 : rewrite the code in a better way',
      \     '6. generate_source_comment : generate source comments',
      \     '7. generate_test           : generate test code',
      \     '8. change                  : extend or change the code as you ask',
      \   ],
      \   'pick': 'Claude: type a number and press Enter (Esc to cancel)',
      \   'nothing': 'Nothing to send. Canceled.',
      \   'canceled': 'Canceled.',
      \   'no_cli': 'Claude: the claude command was not found. Set its full path in g:claude_cli',
      \   'no_curl': 'Claude: curl was not found. Set its full path in g:claude_curl',
      \   'no_auth': 'Claude: no credentials. Sign in with ant auth login, or set an API key (g:claude_api_key / ANTHROPIC_API_KEY)',
      \   'ant_failed': 'Claude: the ant sign-in cannot be used. Run ant auth login in a terminal (%s)',
      \   'ws_newline': 'Claude: g:claude_workspace_id contains a line break',
      \   'start_failed': 'Claude: cannot start: %s',
      \   'busy': 'Claude: still waiting for the previous answer. Stop it with :ClaudeStop first',
      \   'waiting': 'Claude: waiting for the answer... (:ClaudeStop to interrupt)',
      \   'idle': 'Claude: nothing is running',
      \   'finished': 'Claude: the answer is complete',
      \   'stopped': 'Claude: interrupted',
      \   'r_stopped': '[Interrupted]',
      \   'r_cli_error': '[Claude Code error] ',
      \   'r_cli_none': '[No answer from Claude Code] ',
      \   'r_api_error': '[API error] ',
      \   'r_api_none': '[No answer from the API] ',
      \   'exit_code': 'exit code %s',
      \   'h_auth': ' (check your API key or your ant auth login sign-in)',
      \   'h_ws_needed': ' (this is an organization-wide key: set a workspace ID (wrkspc_...) in g:claude_workspace_id)',
      \   'h_ws_wrong': ' (g:claude_workspace_id is not the workspace of this key)',
      \   'h_rate': ' (wait a moment and try again)',
      \   'r_refusal': '[Claude declined to answer this request (stop_reason: refusal)]',
      \   'r_max_tokens': '[The answer was cut off at the g:claude_max_tokens limit]',
      \ },
      \ 'ja': {
      \   'help': [
      \     '1. ask      ：任意の質問を投げる',
      \     '2. explain_source  ：コードの動作概要を説明する',
      \     '3. miss_check   ：コードの品質をレビューし、ミスや疑問点を指摘する',
      \     '4. fix      ：最小の修正で、バグを直す・動作しないコードを修正する',
      \     '5. rewrite  ：コードをより良い書き方に書き直す',
      \     '6. generate_source_comment：ソースコメントを生成する',
      \     '7. generate_test：テストコードを生成する',
      \     '8. change  ：希望に応じてコードを拡張・変更する',
      \   ],
      \   'pick': 'Claude: 番号を入力して Enter (Esc でキャンセル)',
      \   'nothing': '送る内容がありません。キャンセルしました',
      \   'canceled': 'キャンセルしました',
      \   'no_cli': 'Claude: claude コマンドが見つかりません。g:claude_cli にフルパスを設定してください',
      \   'no_curl': 'Claude: curl が見つかりません。g:claude_curl にフルパスを設定してください',
      \   'no_auth': 'Claude: 認証がありません。ant auth login でサインインするか、API キー (g:claude_api_key / ANTHROPIC_API_KEY) を設定してください',
      \   'ant_failed': 'Claude: ant のサインインが使えません。ターミナルで ant auth login を実行してください (%s)',
      \   'ws_newline': 'Claude: g:claude_workspace_id に改行が入っています',
      \   'start_failed': 'Claude: 起動できません: %s',
      \   'busy': 'Claude: 前の応答を待っています。:ClaudeStop で止めてから実行してください',
      \   'waiting': 'Claude: 応答を待っています... (:ClaudeStop で中断)',
      \   'idle': 'Claude: 実行中の応答はありません',
      \   'finished': 'Claude: 応答が終わりました',
      \   'stopped': 'Claude: 中断しました',
      \   'r_stopped': '[中断しました]',
      \   'r_cli_error': '[Claude Code エラー] ',
      \   'r_cli_none': '[Claude Code から応答がありません] ',
      \   'r_api_error': '[API エラー] ',
      \   'r_api_none': '[API から応答がありません] ',
      \   'exit_code': '終了コード %s',
      \   'h_auth': ' (API キーか、ant auth login のサインインを確かめてください)',
      \   'h_ws_needed': ' (組織全体のキーです。g:claude_workspace_id にワークスペース ID (wrkspc_...) を設定してください)',
      \   'h_ws_wrong': ' (g:claude_workspace_id が、このキーのワークスペースと違います)',
      \   'h_rate': ' (少し待ってからもう一度実行してください)',
      \   'r_refusal': '[Claude はこの依頼への回答を断りました (stop_reason: refusal)]',
      \   'r_max_tokens': '[g:claude_max_tokens の上限に達したため、応答が途中で切れています]',
      \ },
      \ }

function! s:Lang() abort
  let l = g:claude_ui_lang
  if empty(l)
    let l = v:lang =~? '^ja' || $LANG =~? '^ja' ? 'ja' : 'en'
  endif
  return l =~? '^ja' ? 'ja' : 'en'
endfunction

" Message for key, with printf arguments if given
function! s:T(key, ...) abort
  let s = get(s:messages[s:Lang()], a:key, s:messages.en[a:key])
  return a:0 ? call('printf', [s] + a:000) : s
endfunction

function! s:Error(msg) abort
  echohl ErrorMsg | echomsg a:msg | echohl None
endfunction

function! s:Prompt(msg) abort
  " imcmdline (turn the IME on in the input line) exists only in Vim
  let has_imcmd = exists('+imcmdline')
  if has_imcmd
    let save_imcmd = &imcmdline
    set imcmdline
  endif
  call inputsave()
  let s = input(a:msg)
  call inputrestore()
  if has_imcmd
    let &imcmdline = save_imcmd
  endif
  return s
endfunction

" ===== Jobs (hides the difference between Vim's job_start and Neovim's jobstart) =====
" Only one request runs at a time. s:req holds its state:
"   job / session (name of the response buffer) / on_line (called per line) / on_done (called at the end)
"   partial (nvim: the unfinished line of stdout / stderr) / exit (exit code) / tmp (files to delete)
let s:req = {}

function! s:Running() abort
  if !has_key(s:req, 'job')
    return 0
  endif
  return has('nvim') ? jobwait([s:req.job], 0)[0] == -1 : job_status(s:req.job) ==# 'run'
endfunction

" Start cmd (a list) and write input to its stdin. Each output line goes to s:req.on_line
function! s:JobStart(cmd, input) abort
  let cwd = !empty($TEMP) ? $TEMP : fnamemodify(tempname(), ':h')
  if has('nvim')
    let s:req.partial = {'stdout': '', 'stderr': ''}
    let opts = {
          \ 'cwd': cwd,
          \ 'on_stdout': function('s:NvimOut'),
          \ 'on_stderr': function('s:NvimOut'),
          \ 'on_exit': function('s:NvimExit'),
          \ }
    let id = jobstart(a:cmd, opts)
    if id <= 0
      return 0
    endif
    let s:req.job = id
    call chansend(id, a:input)
    call chanclose(id, 'stdin')
  else
    let opts = {
          \ 'cwd': cwd,
          \ 'in_io': 'pipe',
          \ 'out_mode': 'nl',
          \ 'err_io': 'out',
          \ 'out_cb': function('s:VimOut'),
          \ 'exit_cb': function('s:VimExit'),
          \ 'close_cb': function('s:VimClose'),
          \ }
    let job = job_start(a:cmd, opts)
    if job_status(job) !=# 'run'
      return 0
    endif
    let s:req.job = job
    call ch_sendraw(job, a:input)
    call ch_close_in(job)
  endif
  return 1
endfunction

" --- Neovim: data is a list of lines; the first continues the last call, the last is unfinished ---
function! s:NvimOut(id, data, event) abort
  if empty(s:req) || s:req.job != a:id
    return
  endif
  let data = copy(a:data)
  let data[0] = s:req.partial[a:event] . data[0]
  let s:req.partial[a:event] = remove(data, -1)
  for l in data
    call s:Line(l)
  endfor
endfunction

function! s:NvimExit(id, code, event) abort
  if empty(s:req) || s:req.job != a:id
    return
  endif
  for rest in values(s:req.partial)
    if rest !=# ''
      call s:Line(rest)
    endif
  endfor
  let s:req.exit = a:code
  call s:Done()
endfunction

" --- Vim: output comes per line. close_cb is called after all output has been delivered ---
function! s:VimOut(ch, msg) abort
  if !empty(s:req)
    call s:Line(a:msg)
  endif
endfunction

function! s:VimExit(job, code) abort
  if !empty(s:req)
    let s:req.exit = a:code
  endif
endfunction

function! s:VimClose(ch) abort
  if !empty(s:req)
    call s:Done()
  endif
endfunction

function! s:Line(line) abort
  let l = substitute(a:line, '\r$', '', '')
  if l !=# ''
    call s:req.on_line(l)
  endif
endfunction

function! s:Done() abort
  let req = s:req
  let s:req = {}
  try
    call req.on_done(req)
  finally
    for f in get(req, 'tmp', [])
      call delete(f)
    endfor
  endtry
endfunction

function! s:Show(text) abort
  call DisplayClaudeResponse(a:text, '', s:req.session)
endfunction

function! s:Decode(line) abort
  try
    let v = json_decode(a:line)
    return type(v) == v:t_dict ? v : {}
  catch
    return {}
  endtry
endfunction

" JSON value as a string (null and the like become the default)
function! s:Str(v, default) abort
  return type(a:v) == v:t_string && a:v !=# '' ? a:v : a:default
endfunction

" ===== 'cli': ask Claude Code (the claude command) a single question =====
function! s:CliPath() abort
  " g:claude_cli > claude on PATH > the default install location
  if !empty(g:claude_cli)
    return expand(g:claude_cli)
  endif
  let exe = exepath('claude')
  if empty(exe)
    let cand = expand('~/.local/bin/claude' . (has('win32') ? '.exe' : ''))
    let exe = executable(cand) ? cand : ''
  endif
  return exe
endfunction

function! s:StartCli(prompt, system, model, effort) abort
  let exe = s:CliPath()
  if empty(exe)
    call s:Error(s:T('no_cli'))
    return 0
  endif
  " --tools ''               : no file access or commands (it only answers the question)
  " --strict-mcp-config      : do not load MCP servers
  " --no-session-persistence : do not keep the conversation in the history
  " The job runs in the temp folder so that the project's settings (CLAUDE.md etc.) are not picked up.
  let cmd = [exe, '-p',
        \ '--output-format', 'stream-json', '--verbose', '--include-partial-messages',
        \ '--tools', '',
        \ '--strict-mcp-config',
        \ '--no-session-persistence',
        \ '--system-prompt', a:system,
        \ '--model', a:model]
  if !empty(a:effort)
    let cmd += ['--effort', a:effort]
  endif
  call extend(s:req, {'on_line': function('s:CliLine'), 'on_done': function('s:CliDone'),
        \ 'shown': 0, 'noise': [], 'stop': ''})
  return s:JobStart(cmd, a:prompt)
endfunction

function! s:CliLine(line) abort
  let ev = s:Decode(a:line)
  if empty(ev)
    call add(s:req.noise, a:line)     " not JSON (an error message etc.)
    return
  endif
  let kind = get(ev, 'type', '')
  if kind ==# 'stream_event'
    let inner = get(ev, 'event', {})
    let delta = type(inner) == v:t_dict ? get(inner, 'delta', {}) : {}
    if type(delta) == v:t_dict && get(inner, 'type', '') ==# 'content_block_delta'
          \ && get(delta, 'type', '') ==# 'text_delta' && !empty(get(delta, 'text', ''))
      call s:Show(delta.text)
      let s:req.shown = 1
    endif
  elseif kind ==# 'result'
    let s:req.stop = s:Str(get(ev, 'stop_reason', ''), 'end_turn')
    if get(ev, 'is_error', 0) is v:true || get(ev, 'is_error', 0) is 1
      call s:Show("\n\n" . s:T('r_cli_error') . s:Str(get(ev, 'result', ''), ''))
      let s:req.shown = 1
    elseif !s:req.shown && !empty(s:Str(get(ev, 'result', ''), ''))
      " No partial text arrived: show the final result at once
      call s:Show(s:Str(ev.result, ''))
      let s:req.shown = 1
    endif
  endif
endfunction

function! s:CliDone(req) abort
  if a:req.stopped
    call DisplayClaudeResponse("\n\n" . s:T('r_stopped'), 'interrupted', a:req.session)
    return
  endif
  if !a:req.shown
    let msg = join(a:req.noise[-5:], ' / ')
    if empty(msg)
      let msg = s:T('exit_code', get(a:req, 'exit', '?'))
    endif
    call DisplayClaudeResponse("\n\n" . s:T('r_cli_none') . msg, '', a:req.session)
  endif
  call DisplayClaudeResponse('', empty(a:req.stop) ? 'end_turn' : a:req.stop, a:req.session)
endfunction

" ===== 'api': call the Anthropic API directly with curl =====
" Returns the authentication header, or '' (after showing why) when there is none.
" Order: API key > ANTHROPIC_AUTH_TOKEN > ant auth login (the same order as the SDKs)
function! s:ApiAuth() abort
  for v in [$ANTHROPIC_API_KEY, get(g:, 'claude_api_key', ''), get(g:, 'anthropic_api_key', '')]
    if !empty(v)
      return 'x-api-key: ' . v
    endif
  endfor
  if !empty($ANTHROPIC_AUTH_TOKEN)
    return 'Authorization: Bearer ' . $ANTHROPIC_AUTH_TOKEN
  endif
  " Sign-in of ant auth login. print-credentials refreshes the token first when it is about to expire
  let ant = !empty(g:claude_ant) ? expand(g:claude_ant) : exepath('ant')
  if empty(ant) || !executable(ant)
    call s:Error(s:T('no_auth'))
    return ''
  endif
  let args = [ant, 'auth', 'print-credentials', '--access-token']
  " Vim's system() takes only a string
  let out = has('nvim') ? system(args) : system(join(map(copy(args), 'shellescape(v:val)')))
  let token = trim(out)
  if v:shell_error || empty(token) || token =~# '\s'
    call s:Error(s:T('ant_failed', get(split(token, '\n'), 0, '')))
    return ''
  endif
  return 'Authorization: Bearer ' . token
endfunction

function! s:StartApi(prompt, system, model, effort) abort
  let curl = !empty(g:claude_curl) ? expand(g:claude_curl) : exepath('curl')
  if empty(curl)
    call s:Error(s:T('no_curl'))
    return 0
  endif
  let auth = s:ApiAuth()
  if empty(auth)
    return 0
  endif
  let body = {
        \ 'model': a:model,
        \ 'max_tokens': str2nr(g:claude_max_tokens),
        \ 'system': a:system,
        \ 'messages': [{'role': 'user', 'content': a:prompt}],
        \ 'stream': v:true,
        \ }
  " No temperature: current models reject non-default values. Use effort to tune the thinking depth.
  if !empty(a:effort)
    let body.output_config = {'effort': a:effort}
  endif
  let headers = [auth, 'anthropic-version: 2023-06-01', 'content-type: application/json']
  " The workspace ID is only for API keys (an OAuth token is already tied to one workspace)
  if auth =~# '^x-api-key:'
    let env_ws = getenv('ANTHROPIC_WORKSPACE_ID')
    let ws = trim(!empty(g:claude_workspace_id) ? g:claude_workspace_id : (env_ws is v:null ? '' : env_ws))
    if ws =~# '[\r\n]'
      call s:Error(s:T('ws_newline'))
      return 0
    endif
    if !empty(ws)
      call add(headers, 'anthropic-workspace-id: ' . ws)
    endif
  endif
  " Server-side fallback after a safety refusal (not supported on Haiku)
  if g:claude_fallbacks && a:model !~# '^claude-haiku'
    call add(headers, 'anthropic-beta: server-side-fallback-2026-07-01')
    let body.fallbacks = 'default'
  endif
  " Credentials and body go through files: on the command line other processes could see them
  let hfile = tempname()
  let bfile = tempname()
  call writefile(headers, hfile)
  call writefile([json_encode(body)], bfile, 'b')
  let cmd = [curl, '-sS', '-N', 'https://api.anthropic.com/v1/messages',
        \ '-H', '@' . hfile, '--data-binary', '@' . bfile]
  call extend(s:req, {'on_line': function('s:ApiLine'), 'on_done': function('s:ApiDone'),
        \ 'shown': 0, 'noise': [], 'stop': '', 'error': '', 'tmp': [hfile, bfile]})
  if !s:JobStart(cmd, '')
    call delete(hfile)
    call delete(bfile)
    return 0
  endif
  return 1
endfunction

" Reads the data: lines of the stream (SSE). An error comes back as one line of JSON
function! s:ApiLine(line) abort
  if a:line =~# '^event:'
    return
  endif
  let ev = s:Decode(substitute(a:line, '^data:\s*', '', ''))
  if empty(ev)
    call add(s:req.noise, a:line)
    return
  endif
  let kind = get(ev, 'type', '')
  if kind ==# 'content_block_delta'
    let delta = get(ev, 'delta', {})
    if type(delta) == v:t_dict && get(delta, 'type', '') ==# 'text_delta' && !empty(get(delta, 'text', ''))
      call s:Show(delta.text)
      let s:req.shown = 1
    endif
  elseif kind ==# 'message_delta'
    let delta = get(ev, 'delta', {})
    if type(delta) == v:t_dict
      let s:req.stop = s:Str(get(delta, 'stop_reason', ''), s:req.stop)
    endif
  elseif kind ==# 'error'
    let err = get(ev, 'error', {})
    let s:req.error = type(err) == v:t_dict ? get(err, 'type', '') . ': ' . get(err, 'message', '') : string(err)
  endif
endfunction

function! s:ApiDone(req) abort
  let s = a:req.session
  if a:req.stopped
    call DisplayClaudeResponse("\n\n" . s:T('r_stopped'), 'interrupted', s)
    return
  endif
  if !empty(a:req.error)
    let hint = a:req.error =~# 'authentication_error' ? s:T('h_auth')
          \ : a:req.error =~# 'anthropic-workspace-id' ? s:T('h_ws_needed')
          \ : a:req.error =~# 'not_found_error: Workspace' ? s:T('h_ws_wrong')
          \ : a:req.error =~# 'rate_limit_error' ? s:T('h_rate') : ''
    call DisplayClaudeResponse("\n\n" . s:T('r_api_error') . a:req.error . hint, '', s)
  elseif !a:req.shown
    let msg = join(a:req.noise[-5:], ' / ')
    call DisplayClaudeResponse("\n\n" . s:T('r_api_none') . (empty(msg) ? s:T('exit_code', get(a:req, 'exit', '?')) : msg), '', s)
  endif
  if a:req.stop ==# 'refusal'
    call DisplayClaudeResponse("\n\n" . s:T('r_refusal'), '', s)
  elseif a:req.stop ==# 'max_tokens'
    call DisplayClaudeResponse("\n\n" . s:T('r_max_tokens'), '', s)
  endif
  call DisplayClaudeResponse('', empty(a:req.stop) ? 'end_turn' : a:req.stop, s)
endfunction

" ===== Visual selection =====
function! s:GetVisualSelection() abort
  let save_reg = @@
  let save_regtype = getregtype('@')
  let save_z = getreg('z')
  let save_ztype = getregtype('z')
  if s:IsVisualNow()
    " Still in Visual mode (the menu was opened from a key). gv here would swap the current
    " and the previous selection and send the old one, so yank as it is
    silent! normal! "zy
  else
    silent! normal! gv"zy
  endif
  let sel = getreg('z')
  call setreg('z', save_z, save_ztype)
  call setreg('@', save_reg, save_regtype)
  return sel
endfunction

function! s:IsVisualNow() abort
  let m = mode()
  return (m ==# 'v' || m ==# 'V' || m ==# "\<C-v>")
endfunction

" ===== Response buffer =====
" Answers arrive asynchronously, so appending never moves the window you are working in
" (you can keep editing another buffer). The response window follows the end if its cursor is there.
let s:resp_buf = {}

function! s:RespBuf(session) abort
  let nr = get(s:resp_buf, a:session, -1)
  return bufexists(nr) ? nr : -1
endfunction

" Create the response buffer and show it in a split if hidden. The cursor goes back to the original window
function! s:OpenRespBuf(session) abort
  let cur = win_getid()
  let nr = s:RespBuf(a:session)
  if nr == -1
    silent execute 'new ' . fnameescape(a:session)
    setlocal buftype=nofile bufhidden=hide noswapfile modifiable wrap
    setlocal filetype=markdown syntax=markdown
    let s:resp_buf[a:session] = bufnr('%')
    let nr = bufnr('%')
  elseif bufwinid(nr) == -1
    execute 'sbuffer ' . nr
  endif
  let wid = bufwinid(nr)
  if wid != -1
    " No folding (markdown plugins may set foldexpr)
    call setwinvar(wid, '&foldmethod', 'manual')
    call setwinvar(wid, '&foldenable', 0)
    call setwinvar(wid, '&foldlevel', 999)
  endif
  call win_gotoid(cur)
endfunction

" Append a piece of the answer to the response buffer (finish_reason is non-empty only at the end)
function! DisplayClaudeResponse(response, finish_reason, claude_session_id) abort
  let nr = s:RespBuf(a:claude_session_id)
  if nr == -1
    return      " the buffer was wiped meanwhile
  endif
  if a:response !=# ''
    " Windows whose cursor is on the last line keep following the end
    let follow = filter(win_findbuf(nr), {_, w -> line('.', w) >= line('$', w)})
    let lines = getbufline(nr, '$')
    let lnum = len(getbufline(nr, 1, '$'))
    let last_line = empty(lines) ? '' : lines[-1]
    " Continue the last line. keepempty=1 keeps empty lines (paragraph breaks)
    let new = split(substitute(last_line . a:response, '\r', '', 'g'), "\n", 1)
    call setbufline(nr, lnum, new)
    for w in follow
      call win_execute(w, 'normal! G')
    endfor
  endif
  if a:finish_reason !=# ''
    echo a:finish_reason ==# 'interrupted' ? s:T('stopped') : s:T('finished')
  endif
endfunction

" Send a prompt to Claude
function! Claude(prompt) abort
  if s:Running()
    echohl WarningMsg | echomsg s:T('busy') | echohl None
    return
  endif
  let model = !empty(g:claude_model) ? g:claude_model : 'claude-opus-5-5'
  let resp = !empty(g:claude_lang) ? ' And respond in ' . g:claude_lang . '.' : ''
  let system = 'You are a helpful expert programmer we are working together to solve complex coding challenges, '
        \ . 'and I need your help. Please make sure to wrap all code blocks in ``` annotate the programming '
        \ . 'language you are using.' . resp
  let session = get(g:, 'claude_session_mode', 0) ? 'claude-persistent-session' : 'claude-chunk'

  let s:req = {'session': session, 'stopped': 0}
  try
    let ok = g:claude_backend ==# 'api'
          \ ? s:StartApi(a:prompt, system, model, g:claude_effort)
          \ : s:StartCli(a:prompt, system, model, g:claude_effort)
  catch
    let ok = 0
    call s:Error(s:T('start_failed', v:exception))
  endtry
  if !ok
    let s:req = {}
    return
  endif
  call s:OpenRespBuf(session)
  if get(g:, 'claude_session_mode', 0)
    call DisplayClaudeResponse("\n\n>>>User:\n" . a:prompt . "\n\n<<<Assistant:\n", '', session)
  endif
  echo s:T('waiting')
endfunction

function! s:ClaudeStop() abort
  if !s:Running()
    echo s:T('idle')
    return
  endif
  let s:req.stopped = 1
  if has('nvim')
    call jobstop(s:req.job)
  else
    call job_stop(s:req.job, 'kill')
  endif
endfunction
command! ClaudeStop call s:ClaudeStop()

" ask: one of s:claude_choices. context: the user's request.
" a:1: the selected text (string), or a number: 0 = do not use the selection
function! SendHighlightedCodeToClaude(ask, context, ...) abort
  " a:1 == 0 avoids picking up the previous selection with gv when called without one
  let sel = (a:0 && type(a:1) == v:t_string) ? a:1 : (a:0 && !a:1) ? '' : s:GetVisualSelection()
  let code = empty(sel) ? '' : "```\n" . sel . "\n```"

  if empty(a:context) && empty(code)
    echo s:T('nothing')
    return
  endif

  if empty(code)
    " Without a selection the request is sent as it is
    let prompt = a:context
  elseif a:ask ==# 'ask'
    let prompt = a:context . "\n" . code
  elseif a:ask ==# 'rewrite'
    let prompt = (len(a:context)
          \ ? 'I have the following code snippet, can you rewrite to ' . a:context . '?'
          \ : 'I have the following code snippet, can you rewrite it more idiomatically?') . "\n" . code . "\n"
  elseif a:ask ==# 'fix'
    let prompt = (len(a:context)
          \ ? 'I have the following code snippet I would want you to fix, ' . a:context . ':'
          \ : 'I have the following code snippet, it has an error I need you to fix:') . "\n" . code . "\n"
  elseif a:ask ==# 'explain_source'
    let prompt = 'Explain what this code does, focusing on the overall structure and purpose.' . "\n" . code
  elseif a:ask ==# 'miss_check'
    let prompt = 'Review the following code and point out possible mistakes, bad practices, or unclear logic.' . "\n" . code
  elseif a:ask ==# 'generate_source_comment'
    let syntax = empty(&syntax) ? 'code' : &syntax
    let prompt = 'Generate inline source comments for the following ' . syntax . ' code, following typical style conventions.' . "\n" . code
  elseif a:ask ==# 'generate_test'
    let prompt = 'Generate a test code for the following snippet.' . "\n" . code
  elseif a:ask ==# 'change'
    let prompt = (empty(a:context)
          \ ? 'I have the following code snippet. Please extend or modify it according to a reasonable improvement you suggest.'
          \ : 'I have the following code snippet. Please extend or modify it according to this request: ' . a:context)
          \ . "\n" . code . "\n"
  else
    let prompt = a:context
  endif

  call Claude(prompt)
endfunction

" Write a commit message for the changes in the current buffer (e.g. the diff in a commit buffer)
function! ClaudeGenerateCommitMessage() abort
  let text = join(getline(1, '$'), "\n")
  call Claude('I have the following code changes, can you write a helpful commit message, including a short title?' . "\n" . text)
endfunction

" ===== Help + menu =====
let s:claude_choices = ['ask', 'explain_source', 'miss_check', 'fix', 'rewrite',
      \ 'generate_source_comment', 'generate_test', 'change']

let s:claude_menu_items = ['1. Ask', '2. Explain_Source', '3. Miss_Check', '4. Fix', '5. Rewrite',
      \ '6. Generate_Source_Comment', '7. Generate_Test', '8. Change']

" Run the item chosen by number (from 1). Shared by the popup menu and the list menu
function! s:ClaudeRunChoice(nr, has_sel) abort
  let max = (type(a:has_sel) == v:t_string || a:has_sel) ? len(s:claude_choices) : 1   " no selection: Ask only
  if a:nr < 1 || a:nr > max
    return
  endif
  let choice = s:claude_choices[a:nr - 1]

  " ask and change take a request from the user
  if choice ==# 'ask' || choice ==# 'change'
    let ctx = s:Prompt('Prompt > ')
    if empty(ctx)
      echo s:T('canceled')
      return
    endif
  else
    let ctx = ''
  endif

  call SendHighlightedCodeToClaude(choice, ctx, a:has_sel)
endfunction

if exists('*popup_create')
  " ---------- Vim: popup menu ----------
  let s:claude_help_id = 0

  function! s:CloseClaudeHelp() abort
    if s:claude_help_id != 0
      call popup_hide(s:claude_help_id)
      let s:claude_help_id = 0
    endif
  endfunction

  function! s:OpenClaudeHelp() abort
    call s:CloseClaudeHelp()
    let help = s:T('help')

    " Size (counts double-width characters)
    let maxw = 0
    for l in help
      let maxw = max([maxw, strdisplaywidth(l)])
    endfor
    let width = maxw + 4
    let height = len(help) + 2

    let opts = {
          \ 'title': ' Claude Help ',
          \ 'pos':  'topleft',
          \ 'zindex': 180,
          \ 'padding': [0,1,0,1],
          \ 'borderchars': ['─','│','─','│','╭','╮','╯','╰'],
          \ 'border': [0,0,0,0],
          \ 'maxheight': height,
          \ 'wrap': 0,
          \ 'mapping': 0,
          \ 'scrollbar': 0,
          \ 'close': 'click',
          \ 'highlight': 'Normal',
          \ 'borderhighlight': ['Pmenu']
          \ }
    if g:claude_help_placement ==# 'cmd'
      " Full width, just above the command line
      let opts.col = 1
      let opts.line = max([1, &lines - (&cmdheight > 0 ? &cmdheight : 1) - height + 1])
      let opts.minwidth = &columns - 2
      let opts.maxwidth = &columns - 2
    else
      " At the right edge
      let opts.col = max([1, &columns - width - 1])
      let opts.line = 1
      let opts.minwidth = width
      let opts.maxwidth = width
    endif

    let s:claude_help_id = popup_create(help, opts)
    return s:claude_help_id
  endfunction

  function! s:ClaudeMenuSink(id, result) abort
    call popup_hide(a:id)
    call s:CloseClaudeHelp()
    if a:result <= 0 | return | endif
    call s:ClaudeRunChoice(a:result, s:IsVisualNow())
  endfunction

  function! s:ClaudeMenuFilter(id, key) abort
    " Digits 1..8 choose at once
    if a:key =~# '^[1-8]$'
      call s:ClaudeMenuSink(a:id, str2nr(a:key))
      return 1
    endif
    " Other keys go to the standard menu filter (Up/Down/Enter/Esc etc.)
    return popup_filter_menu(a:id, a:key)
  endfunction

  " a:1 == 1: menu only (no help)
  function! ClaudeMenu(...) range abort
    if !(a:0 && a:1)
      call s:OpenClaudeHelp()
    endif
    let has_sel = s:IsVisualNow()
    let items = has_sel ? s:claude_menu_items : s:claude_menu_items[0:0]

    let opts = {
          \ 'pos': 'topleft',
          \ 'line': 'cursor',
          \ 'col': 'cursor+2',
          \ 'title': ' Claude ',
          \ 'highlight': 'Question',
          \ 'borderchars': ['─','│','─','│','╭','╮','╯','╰'],
          \ 'border': [0,0,0,0],
          \ 'cursorline': 1,
          \ 'padding': [0,1,0,1],
          \ 'mapping': 0,
          \ 'filter': function('s:ClaudeMenuFilter'),
          \ 'callback': function('s:ClaudeMenuSink'),
          \ 'close': 'click',
          \ 'zindex': 210
          \ }
    call popup_create(items, opts)
  endfunction

else
  " ---------- Neovim: no popup_create, so list the items on the command line and pick a number ----------
  " a:1 == 1: short item names, otherwise the list with descriptions
  function! ClaudeMenu(...) range abort
    let has_sel = s:IsVisualNow()
    " Take the selection before showing the list (an input line opened in Visual mode loses the first character)
    let sel = has_sel ? s:GetVisualSelection() : 0
    let items = (a:0 && a:1) ? copy(s:claude_menu_items) : copy(s:T('help'))
    if !has_sel
      let items = items[0:0]
    endif
    call inputsave()
    let nr = inputlist([s:T('pick')] + items)
    call inputrestore()
    redraw
    call s:ClaudeRunChoice(nr, sel)
  endfunction
endif

" :Claude  -> help + menu
" :Claude! -> menu only
command! -range -bang Claude call ClaudeMenu(<bang>0)

vnoremap <silent> <Plug>(claude-menu) :call ClaudeMenu()<CR>

command! -range -nargs=? ClaudeAsk call SendHighlightedCodeToClaude('ask', <q-args>, <range>)
command! -range -nargs=? ClaudeExplainSource call SendHighlightedCodeToClaude('explain_source', <q-args>, <range>)
command! -range -nargs=? ClaudeMissCheck call SendHighlightedCodeToClaude('miss_check', <q-args>, <range>)
command! -range -nargs=? ClaudeFix call SendHighlightedCodeToClaude('fix', <q-args>, <range>)
command! -range -nargs=? ClaudeRewrite call SendHighlightedCodeToClaude('rewrite', <q-args>, <range>)
command! -range -nargs=? ClaudeGenerateSourceComment call SendHighlightedCodeToClaude('generate_source_comment', <q-args>, <range>)
command! -range -nargs=? ClaudeGenerateTest call SendHighlightedCodeToClaude('generate_test', <q-args>, <range>)
command! -range -nargs=? ClaudeChange call SendHighlightedCodeToClaude('change', <q-args>, <range>)
command! ClaudeGenerateCommit call ClaudeGenerateCommitMessage()
