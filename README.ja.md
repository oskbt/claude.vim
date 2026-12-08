[English](README.md) | 日本語

# claude.vim

Vim / Neovim からコードについて Claude に質問するプラグインです。コードを選んでメニューから操作を
選ぶと、答えが分割ウィンドウに届いた分から表示されます。待っている間も編集を続けられます。

- Python は使いません。要求は非同期のジョブ (Vim は `job_start`、Neovim は `jobstart`) で動きます。
- 呼び出し先は 2 つから選べます。
  - `cli` (既定): Claude Code の `claude` コマンド。API キーは不要で、Claude Code のログインを使います。
  - `api`: `curl` で Anthropic の API を直接呼びます。API キーか `ant auth login` のサインインを使います。
- メッセージは日本語と英語に対応しています (`v:lang` から選びます。`g:claude_ui_lang` で指定もできます)。

## 必要なもの

- Vim 8.2 以降、または Neovim 0.5 以降
- `cli` のとき: [Claude Code](https://code.claude.com/docs/ja/overview) (`claude` が `PATH` か `~/.local/bin` にあること)
- `api` のとき: `curl` と、下の認証のどれか

## インストール

[vim-plug](https://github.com/junegunn/vim-plug):

```vim
Plug 'oskbt/claude.vim'
```

[lazy.nvim](https://github.com/folke/lazy.nvim):

```lua
{ 'oskbt/claude.vim' }
```

Vim 標準のパッケージ:

```sh
git clone https://github.com/oskbt/claude.vim ~/.vim/pack/plugins/start/claude.vim
```

## 使い方

ビジュアルモードでコードを選んで `:Claude` を実行します (キーに `<Plug>(claude-menu)` を割り当てても使えます)。
メニューが開くので、番号を押すか Enter で選びます。

| 番号 | 操作 | 内容 |
|------|------|------|
| 1 | ask | 任意の質問を投げる (選択があれば付けて送る) |
| 2 | explain_source | コードの動作概要を説明する |
| 3 | miss_check | コードの品質をレビューし、ミスや疑問点を指摘する |
| 4 | fix | 最小の修正で、バグを直す・動作しないコードを修正する |
| 5 | rewrite | コードをより良い書き方に書き直す |
| 6 | generate_source_comment | ソースコメントを生成する |
| 7 | generate_test | テストコードを生成する |
| 8 | change | 希望に応じてコードを拡張・変更する |

選択がないときは「ask」だけが出ます。

答えは分割ウィンドウの Markdown バッファに書き足されます。カーソルは元のウィンドウに残るので、
届くのを待たずに編集を続けられます。応答ウィンドウのカーソルが最終行にあれば、末尾を追いかけます。

### コマンド

| コマンド | |
|----------|---|
| `:Claude` | 説明付きのメニュー (Vim では説明をポップアップで出す) |
| `:Claude!` | メニューだけ |
| `:ClaudeAsk [質問]` | 質問する。ビジュアルモードから呼ぶと選択も付ける (`:'<,'>ClaudeAsk ...`) |
| `:ClaudeExplainSource`、`:ClaudeMissCheck`、`:ClaudeFix`、`:ClaudeRewrite`、`:ClaudeGenerateSourceComment`、`:ClaudeGenerateTest`、`:ClaudeChange [希望]` | 選択に対してメニューの操作をする |
| `:ClaudeGenerateCommit` | 今のバッファの変更からコミットメッセージを作る |
| `:ClaudeStop` | 応答の途中で止める |

割り当ての例:

```vim
xmap <Leader>c <Plug>(claude-menu)
nnoremap <Leader>c <Cmd>Claude<CR>
```

## 設定

```vim
let g:claude_backend = 'cli'          " 'cli' (Claude Code) か 'api' (curl)
let g:claude_model = 'claude-opus-5-5'
let g:claude_effort = ''              " '' ならモデルの既定。low / medium / high / xhigh / max
let g:claude_lang = ''                " 答えの言語。日本語で答えてほしいなら 'japanese'
let g:claude_session_mode = 0         " 1: 質問と答えを 1 つのバッファに追記していく
let g:claude_ui_lang = ''             " 'en' / 'ja'。'' なら v:lang から選ぶ
let g:claude_help_placement = 'cmd'   " (Vim) 説明のポップアップをコマンドラインの上 ('cmd') か右端 ('right') に出す
let g:claude_cli = ''                 " claude のフルパス。'' なら PATH と ~/.local/bin から探す
" 以下は 'api' のときだけ
let g:claude_curl = ''                " curl のフルパス。'' なら PATH から探す
let g:claude_ant = ''                 " ant のフルパス。'' なら PATH から探す
let g:claude_max_tokens = 64000
let g:claude_workspace_id = ''        " 下を参照
let g:claude_fallbacks = 1            " 安全分類で断られたとき、別のモデルで自動的にやり直す
```

### `api` の認証

上から順に探し、最初に見つかったものを使います (Anthropic の SDK と同じ順です)。

1. API キー: 環境変数 `ANTHROPIC_API_KEY`、または `g:claude_api_key` / `g:anthropic_api_key`
2. OAuth トークン: 環境変数 `ANTHROPIC_AUTH_TOKEN`
3. `ant` CLI のサインイン (おすすめ。API キーを作らずに済みます)。一度 `ant auth login` を実行しておくと、
   呼ぶたびに `ant auth print-credentials --access-token` で短命のトークンをもらって使います。

API キーは、公開する vimrc には書かないでください。コミットしない別のファイルに書いて `source` します。

認証と本文は一時ファイルで curl に渡します。コマンドラインには出さないので、ほかのプロセスからは見えません。

### ワークスペース ID

`g:claude_workspace_id` (なければ環境変数 `ANTHROPIC_WORKSPACE_ID`) を設定すると、API キーを使うときだけ
`anthropic-workspace-id` ヘッダーを付けます。

- 組織全体のキー (サービスアカウントのキーを含む) では必須です。ないと API は 400 を返します。
- ワークスペースのキーなら不要です。付けるなら、そのキーのワークスペースの ID にしてください。違うと 404 になります。

## 補足

- `cli` では答えるだけにしています。ツール、MCP サーバー、プロジェクトの設定は使わず、会話も履歴に残しません。
- 同時に動く要求は 1 つだけです。次を始める前に `:ClaudeStop` で止めてください。

## ライセンス

MIT です。[LICENSE](LICENSE) を見てください。

ChatGPT 版は [chatgpt.vim](https://github.com/oskbt/chatgpt.vim) です。
