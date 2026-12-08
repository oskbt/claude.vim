English | [日本語](README.ja.md)

# claude.vim

Ask Claude about your code from Vim / Neovim: select some code, pick an action from the menu,
and the answer streams into a split while you keep editing.

- No Python. The request runs as an asynchronous job (`job_start` in Vim, `jobstart` in Neovim).
- Two backends:
  - `cli` (default): Claude Code's `claude` command. No API key needed; it uses your Claude Code sign-in.
  - `api`: the Anthropic API through `curl`, with an API key or an `ant auth login` sign-in.
- English or Japanese messages (chosen from `v:lang`, or set `g:claude_ui_lang`).

## Requirements

- Vim 8.2+ or Neovim 0.5+
- Backend `cli`: [Claude Code](https://code.claude.com/docs/en/overview) (`claude` on `PATH`, or in `~/.local/bin`)
- Backend `api`: `curl`, and one of the credentials below

## Installation

[vim-plug](https://github.com/junegunn/vim-plug):

```vim
Plug 'oskbt/claude.vim'
```

[lazy.nvim](https://github.com/folke/lazy.nvim):

```lua
{ 'oskbt/claude.vim' }
```

Vim's built-in packages:

```sh
git clone https://github.com/oskbt/claude.vim ~/.vim/pack/plugins/start/claude.vim
```

## Usage

Select code in Visual mode and run `:Claude` (or map a key to `<Plug>(claude-menu)`).
A menu opens; press a number or choose with Enter.

| # | Action | What it does |
|---|--------|--------------|
| 1 | ask | Ask anything (the selection is attached if there is one) |
| 2 | explain_source | Explain what the code does |
| 3 | miss_check | Review the code and point out mistakes or doubts |
| 4 | fix | Fix bugs or broken code with minimal changes |
| 5 | rewrite | Rewrite the code in a better way |
| 6 | generate_source_comment | Generate source comments |
| 7 | generate_test | Generate test code |
| 8 | change | Extend or change the code as you ask |

Without a selection only "ask" is offered.

The answer goes to a Markdown buffer in a split. Your cursor stays where it was, so you can
keep editing while the answer arrives. The response window follows the end of the answer if
its cursor is on the last line.

### Commands

| Command | |
|---------|---|
| `:Claude` | Menu with the help text (Vim shows the help in a popup) |
| `:Claude!` | Menu only |
| `:ClaudeAsk [text]` | Ask, with the selection if called from Visual mode (`:'<,'>ClaudeAsk ...`) |
| `:ClaudeExplainSource`, `:ClaudeMissCheck`, `:ClaudeFix`, `:ClaudeRewrite`, `:ClaudeGenerateSourceComment`, `:ClaudeGenerateTest`, `:ClaudeChange [text]` | The menu actions, on the selection |
| `:ClaudeGenerateCommit` | Write a commit message for the changes in the current buffer |
| `:ClaudeStop` | Stop the running answer |

Mapping example:

```vim
xmap <Leader>c <Plug>(claude-menu)
nnoremap <Leader>c <Cmd>Claude<CR>
```

## Settings

```vim
let g:claude_backend = 'cli'          " 'cli' (Claude Code) or 'api' (curl)
let g:claude_model = 'claude-opus-5-5'
let g:claude_effort = ''              " '' = model default; low / medium / high / xhigh / max
let g:claude_lang = ''                " language of the answers, e.g. 'japanese'
let g:claude_session_mode = 0         " 1: keep all questions and answers in one buffer
let g:claude_ui_lang = ''             " 'en' / 'ja'; '' = from v:lang
let g:claude_help_placement = 'cmd'   " (Vim) help popup above the command line ('cmd') or at the right ('right')
let g:claude_cli = ''                 " full path to claude; '' = PATH and ~/.local/bin
" backend 'api' only
let g:claude_curl = ''                " full path to curl; '' = PATH
let g:claude_ant = ''                 " full path to ant; '' = PATH
let g:claude_max_tokens = 64000
let g:claude_workspace_id = ''        " see below
let g:claude_fallbacks = 1            " retry on another model after a safety refusal
```

### Credentials for the `api` backend

The first one found is used (the same order as the Anthropic SDKs):

1. An API key: the environment variable `ANTHROPIC_API_KEY`, or `g:claude_api_key` / `g:anthropic_api_key`
2. An OAuth token: the environment variable `ANTHROPIC_AUTH_TOKEN`
3. The `ant` CLI sign-in (recommended: no API key to create). Run `ant auth login` once; each request then gets a
   short-lived token from `ant auth print-credentials --access-token`.

Keep an API key out of a vimrc you share: put it in a separate file that is not committed and `source` it.

The credentials and the request body are passed to curl through temporary files, not on the command line,
so other processes cannot see them.

### Workspace ID

`g:claude_workspace_id` (or the environment variable `ANTHROPIC_WORKSPACE_ID`) adds the
`anthropic-workspace-id` header, only when an API key is used.

- Organization-wide keys (including service account keys) need it; without it the API answers 400.
- Workspace keys don't need it. If you set it, it must be the key's own workspace, or the API answers 404.

## Notes

- With the `cli` backend, Claude only answers: tools, MCP servers and the project's settings are turned off,
  and the conversation is not saved to the history.
- One request runs at a time. Stop it with `:ClaudeStop` before starting another.

## License

MIT. See [LICENSE](LICENSE).

The sibling plugin for ChatGPT is [chatgpt.vim](https://github.com/oskbt/chatgpt.vim).
