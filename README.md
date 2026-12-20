# TermKit

[中文](#中文) | [English](#english)

---

## 中文

一套轻量、稳定、跨平台的终端一键提效工具箱（**macOS / Linux / WSL / Windows PowerShell 7 & 5.1 / Termius / Ghostty / VS Code**），无论是全新裸机还是已有旧配置，都支持**一键替换与一键还原**。

- **全系统开箱即用**：Starship 提示符 + 11 个固定稳定版单文件 CLI 工具 + 2 个轻量 Zsh 脚本插件 + 17 个高频快捷命令（零登录刷屏、零联网更新检查、除提示符/补全外所有 TUI 工具均为 0 ms 开壳开销）。
- **包管理器自动补齐**：macOS 缺少 Homebrew 时自动安装 Homebrew（`--no-brew` 可跳过）；Windows 缺少 `winget`/`scoop` 时自动免管理员安装 Scoop（`-NoPkgMgr` 可跳过）；Linux 无需 `sudo`，直接将单文件二进制装到 `~/.local/bin`。
- **绝不破坏系统原语**：`ls`、`cat`、`cd`、`rm`、`grep`、`find` 保持 100% 原生，高危指令与 AI 工具发出的命令绝不冲突报错。
- **终端自动适配**：Ghostty / Termius / Windows Terminal 保留完整图标，**macOS 默认终端（`Apple_Terminal`）**与 Linux 控制台自动切换纯 ASCII，零方框乱码。
- **冲突自动禁用、随时一键还原**：自动以可逆方式禁用 `p10k` / `oh-my-posh` / `ZSH_THEME` / 旧版 `starship init`（保留其他插件），所有修改自动 `.bak-*` 备份，随时 `--uninstall` 逐字节还原。

### 快速启动（一键安装）

> Win 与 Unix 仅一键入口命令不同，装好后的 **15 个快捷命令（`ll`/`la`/`lt`/`bcat`/`z`/`mkcd`/`ff`/`ports`/`gst`/`termkit --help` 等）在全平台完全一致**。

#### macOS / Linux / WSL

```bash
curl -fsSL https://raw.githubusercontent.com/zaynlee-Z/termkit/main/install.sh | bash
```

#### Windows（PowerShell 7 或自带 PowerShell 5.1）

```powershell
irm https://raw.githubusercontent.com/zaynlee-Z/termkit/main/install-windows.ps1 | iex
```

> 装完重开终端，输入 **`termkit --help`** 随时查阅速查表（或 **`termkit status`** 查看工具状态）。
>
> 如想安装前先做只读诊断与预览（不改动任何文件），可单独运行：
>
> ```bash
> curl -fsSL https://raw.githubusercontent.com/zaynlee-Z/termkit/main/install.sh | bash -s -- --check
> ```

### 三档模式与常用参数

默认一键装齐；在无网、无权限或轻量 VPS 上可加参数降级（任一工具缺失均自动降级到系统原生命令，零报错）：

| 档位 | macOS / Linux / WSL | Windows | 包含内容 | 适用场景 |
| :--- | :--- | :--- | :--- | :--- |
| **全套（默认）** | `--full` | `-Tier Full` | Starship + Zsh 插件 + 全部 11 个 CLI 工具 + 快捷命令 | 日常主力机（新机/旧机通用） |
| **标准** | `--standard` | `-Tier Standard` | Starship + Zsh 插件 + `fzf` `zoxide` + 快捷命令 | 轻量环境（已有其余工具自动启用） |
| **极简** | `--minimal` | `-Tier Minimal` | 仅 Starship + 零依赖 Shell 手感 + 快捷命令（纯原生降级） | 裸机 VPS / 容器 / Termius 应急 |

### 默认安装的工具与插件清单（支持按需过滤跳过）

> 默认 `--full` 全部装齐；任意不想要的工具都可用 `--skip`（Unix）或 `-Skip`（Windows）精准过滤（如 `--skip yazi,lazygit,btm,jq`），不影响 Bash/Zsh/Fish/PowerShell 任何已有功能。

| 类型 | 名称 | 作用 | 开壳耗时影响 |
| :--- | :--- | :--- | :---: |
| **提示符** | `starship` | 跨 Shell 提示符引擎（核心必装） | ~15–25 ms（缓存） |
| **Zsh 插件** | `zsh-autosuggestions`、`zsh-syntax-highlighting` | 仅在 Zsh 下自动安装（Fish/PS7 用原生，Bash 不装；`--no-zsh-plugins` 可跳过） | ~10 ms |
| **导航与搜索** | `fzf`、`zoxide`、`ripgrep` (`rg`) | 模糊历史/选文件、智能目录跳转、极速搜索 | ~2 ms（缓存） |
| **查看与管理** | `eza`、`bat`、`yazi` | 彩色目录列表、高亮看文件、交互式文件管理与终端看图 | **0 ms** |
| **Git 增强** | `lazygit` (`lg`)、`delta` | 交互式 Git TUI、Git Diff 语法高亮（自动配 `GIT_PAGER`，不改 `.gitconfig`） | **0 ms** |
| **运维与信息** | `bottom` (`btm`)、`jq`、`fastfetch` | 跨平台系统监控、`JSON` 处理、按需硬件/系统概览（绝不登录自动刷屏） | **0 ms** |

```bash
# Unix 常用参数（本地 ./install.sh 或 curl ... | bash -s -- <参数>）
--skip yazi,btm    # 过滤跳过指定工具（支持逗号分隔，或设 TERMKIT_SKIP=yazi,btm）
--theme tokyo-night # 可选：安装时顺便为 Ghostty 应用配色主题（默认不修改终端配色）
--font nf3         # 可选：按需安装 JetBrainsMono Nerd Font v3/v2（~9.5 MB，免 root）
--clean            # 可选：自动按块清理旧 rc 重复钩子（保留环境变量，自动备份）
--plain            # 全终端强制纯 ASCII 无图标
--no-tools         # 跳过安装全部 10 个可选 CLI 工具
--no-zsh-plugins   # 不安装 Zsh 自动建议/语法高亮插件
--no-brew          # macOS 不自动安装 Homebrew
--no-install       # 不下载任何二进制，只部署配置与 Hook
--shell zsh        # 只配置指定 Shell（auto | bash | zsh | fish | all）
--uninstall        # 一键卸载并还原被禁用的旧提示符行
--help [-cn]       # 查看完整帮助（加 -cn 中文）
```

```powershell
# Windows 常用参数（.\install-windows.ps1，远程 irm | iex 可用 $env:TERMKIT_SKIP="yazi,btm"）
-Tier Minimal      # 切换档位：Full (默认) | Standard | Minimal
-Skip yazi,btm     # 过滤跳过指定工具（逗号分隔）
-Theme tokyo-night # 可选：安装时顺便为 Windows Terminal 应用配色主题（默认不修改终端配色）
-Font nf3          # 可选：按需安装 JetBrainsMono Nerd Font v3/v2 并写入 WT（~9.5 MB）
-Clean             # 可选：自动按块清理旧 Profile 重复钩子（保留环境变量，自动备份）
-Plain             # 强制纯 ASCII 无图标
-NoTools           # 跳过安装全部 10 个可选 CLI 工具
-NoPkgMgr          # 不自动补装 Scoop
-NoInstall         # 只部署配置与 Profile
-WslDistro Ubuntu  # 同步指定 WSL 发行版（-AllWsl 同步全部，-SkipWsl 跳过，-InitWsl 顺便在 WSL 内运行 install.sh）
-ConfigureGitBash  # 顺便配置 Git Bash
-Uninstall         # 一键卸载并还原旧 Profile 提示符行
```

> **关于 CMD**：Starship 官方不支持原生 `cmd.exe`，如需在 CMD 中使用请先安装 [Clink](https://chrisant996.github.io/clink/)。

### 快捷命令速查（终端内运行 `termkit --help` 随时查看）

> **注意**：`ls` / `cat` / `cd` / `rm` / `grep` / `find` 保持原样未改动；删除仍是原生 `rm -rf`，Git 写操作仍是原生 `git commit` / `git push`。

| 分类 | 命令 | 作用 | 无现代工具时的降级 |
| :--- | :--- | :--- | :--- |
| **查看** | `l [路径]` | 紧凑横向多列网格（解决 `pwsh` 竖列 `ls`） | `eza` → `ls -C` / `Format-Wide` |
| | `ll [路径]` / `la [路径]` | 详情列表 / 含隐藏文件（大小 + Git 状态） | `eza` → 彩色 `ls -lh` / `Get-ChildItem` |
| | `lt [-N] [路径]` | 目录树（默认 2 层，支持 `lt -3` / `lt 3` 指定深度） | `eza` → `tree -L` → `find` |
| | `bcat <文件>` | 语法高亮查看（无行号边框，方便 SSH 拖选复制；`-n` 显行号） | `bat` / `batcat` → `cat` / `Get-Content` |
| | `y [路径]` | 交互式文件管理 + 终端看图（按 `q` 退出并自动 `cd` 到当前目录，`Q` 不切换） | `yazi`（仅调用时启动，0 开壳开销） |
| | `fm [路径]` | 用系统文件管理器打开当前目录或默认程序打开文件 | macOS `open` / Win & WSL `Explorer` / Linux `xdg-open` |
| **导航** | `.. [N]` / `...` | 向上跳 1 或 N 级（如 `.. 3`） / 上 2 级 | 原生 `cd` |
| | `z <词>` / `zi` | 智能目录跳转 / `fzf` 交互选目录 | `zoxide` 未装时静默跳过 |
| | `Ctrl+R` / `Ctrl+T` | 模糊搜历史命令 / 模糊选文件 | `fzf` 未装时回退原生搜索 |
| **实用** | `mkcd <目录>` | 建目录并立即进入 | 全平台原生 |
| | `ff <词> [目录]` | 按文件名快速递归搜索（支持指定目录） | `rg` → `find` / `Get-ChildItem` |
| | `ports [过滤词]` | 查看监听 TCP 端口（如 `ports 3000` / `ports node`） | macOS `lsof` / Linux `ss` / Win `Get-NetTCPConnection` |
| | `btm` / `jq` / `fastfetch` | 交互式系统监控 / JSON 处理 / 系统信息概览 | 按需手动调用（0 登录刷屏与启动开销） |
| **Git** | `gst` / `gd` / `gds` / `glog [-N]` | `status -sb` / `diff` / `--staged`（`delta` 高亮） / 紧凑提交图（如 `glog -5`） | 原生 `git` |
| | `lg` | 交互式 Git TUI（暂存块/分支/冲突/历史） | `lazygit`（按需启动，0 开壳开销） |
| **帮助与管理** | `termkit --help [-cn]` / `status` / `bench` / `clean` / `mode` / `font` / `theme` / `update` / `refresh` | 速查 / 状态 / 延迟体检 / 交互式净化 / 图标模式 / 字体 / 主题 / 更新 / 重建缓存 | 全平台内置 |

### 可选终端配色主题（Ghostty & Windows Terminal 独立切换）

> 默认一键安装**不会**改动你的终端配色；需要时可随时用独立命令 `termkit theme` 切换（自动备份配置文件，支持 `reset` 还原），也可在安装时加 `--theme <id>` / `-Theme <id>` 一步到位。

内置 **9 套精选配色**（Ghostty 与 Windows Terminal 共享同一份色板）：
`tokyo-night` · `termius-dark` · `aura` · `one-dark` · `one-light` · `github-dark` · `github-light` · `catppuccin-mocha` · `kanagawa`

```bash
termkit theme list           # 查看全部 9 套主题及色块预览
termkit theme tokyo-night    # 应用主题（WT 秒级实时变色；Ghostty 按 Cmd/Ctrl+Shift+, 重载）
termkit theme install-all    # 一次性导入全部 9 套主题，供 GUI 设置里随时挑选
termkit theme reset          # 还原原终端配色配置
```

### 字体管理（按需可选，无字体自动降级纯 ASCII）

> 默认安装**不会**下载字体；在 `auto` 模式下，如果未检测到 Nerd Font（或 Windows Terminal 未配置 Nerd Font），自动平滑降级为**纯 ASCII 无图标模式**（告别 `?` 与方框；Ghostty / WezTerm / Termius / SSH 内置字体不受影响）。需要图标时可按需选择安装 v3 或 v2（仅下载 4 个核心字重 ~9.5 MB，用户本地安装免 root/管理员）：

```bash
termkit font list            # 查看当前字体检测状态与可选版本
termkit font nf3             # 安装 JetBrainsMono Nerd Font v3 并自动写入 WT / Ghostty（推荐）
termkit font nf2             # 安装 JetBrainsMono Nerd Font v2（经典 BMP 图标）
termkit font reset           # 卸载 TermKit 管理的字体并还原终端字体配置
```

### 一键卸载与还原

所有改动的配置文件均自动备份为 `*.bak-<时间戳>`；随时一键清理并还原被禁用的旧提示符框架：

macOS / Linux / WSL：

```bash
curl -fsSL https://raw.githubusercontent.com/zaynlee-Z/termkit/main/install.sh | bash -s -- --uninstall
```

Windows：

```powershell
.\install-windows.ps1 -Uninstall
```

---

## English

A lightweight, stable, cross-platform one-click terminal productivity kit for **macOS, Linux, WSL, Windows (PowerShell 7 & 5.1), Termius, Ghostty, and VS Code** — works cleanly on both brand-new machines and existing setups with **one-click replacement and lossless restore**.

- **Out-of-the-Box Setup**: Starship prompt + 11 pinned stable single-binary CLI tools + 2 lightweight Zsh script plugins + 17 curated shortcuts. Zero login banners, zero network update checks on startup, and 0 ms startup impact from all on-demand TUI tools.
- **Auto Package Manager Bootstrap**: Automatically installs **Homebrew** on macOS when missing (`--no-brew` to skip) and **Scoop** (user-local, no admin required) on Windows when neither `winget` nor `scoop` is present (`-NoPkgMgr` to skip). On non-root Linux, downloads pinned static binaries straight to `~/.local/bin` with zero `sudo`.
- **System Primitives Untouched**: `ls`, `cat`, `cd`, `rm`, `grep`, and `find` are never shadowed — scripts, destructive commands, and AI-agent commands stay 100% compatible.
- **Smart Terminal Compatibility**: Full Nerd Font icons on Ghostty / Termius / Windows Terminal, with automatic pure-ASCII fallback on **macOS Terminal.app (`Apple_Terminal`)** and Linux TTY (`TERM=linux`).
- **Safe Conflict Disabling & One-Click Restore**: Reversibly disables conflicting prompt hooks (`p10k`, `oh-my-posh`, `ZSH_THEME`, legacy `starship init`) while preserving non-prompt plugins, creates timestamped `.bak-*` backups, and restores byte-for-byte on `--uninstall`.

### Quick Start

> Only the one-line bootstrap differs between Unix and Windows — all **15 TermKit commands (`ll`, `la`, `lt`, `bcat`, `z`, `mkcd`, `ff`, `ports`, `gst`, `termkit --help`, etc.) work identically across every OS**.

#### macOS / Linux / WSL

```bash
curl -fsSL https://raw.githubusercontent.com/zaynlee-Z/termkit/main/install.sh | bash
```

#### Windows (PowerShell 7 or built-in Windows PowerShell 5.1)

```powershell
irm https://raw.githubusercontent.com/zaynlee-Z/termkit/main/install-windows.ps1 | iex
```

> Reopen your terminal and run **`termkit --help`** anytime for the cheat sheet (or **`termkit status`** to inspect active mode & tools).
>
> To run a read-only diagnostic and live prompt preview before installing (changes nothing):
>
> ```bash
> curl -fsSL https://raw.githubusercontent.com/zaynlee-Z/termkit/main/install.sh | bash -s -- --check
> ```

### Tiers & Options

Full install is enabled by default; pass a tier or opt-out flag on constrained/offline hosts (missing tools degrade gracefully to native commands with zero errors):

| Tier | macOS / Linux / WSL | Windows | Included | Best For |
| :--- | :--- | :--- | :--- | :--- |
| **Full (default)** | `--full` | `-Tier Full` | Starship + Zsh plugins + all 11 CLI tools + shortcuts | Daily workstations (fresh or existing) |
| **Standard** | `--standard` | `-Tier Standard` | Starship + Zsh plugins + `fzf`, `zoxide` + shortcuts | Lightweight dev boxes (auto-uses existing tools) |
| **Minimal** | `--minimal` | `-Tier Minimal` | Starship + zero-dependency shell ergonomics + shortcuts (native fallbacks) | Minimal VPS / containers / jump hosts |

### Included Tools & Plugins (Filterable via `--skip` / `-Skip`)

> All tools below are installed by default in `Full` tier. Exclude any tool with `--skip` (Unix) or `-Skip` (Windows), e.g., `--skip yazi,lazygit,btm,jq`.

| Category | Name | Purpose | Shell Startup Impact |
| :--- | :--- | :--- | :---: |
| **Prompt** | `starship` | Cross-shell prompt engine (core) | ~15–25 ms (cached) |
| **Zsh Plugins** | `zsh-autosuggestions`, `zsh-syntax-highlighting` | Zsh only (Fish/PS7 use native built-ins; skip via `--no-zsh-plugins`) | ~10 ms |
| **Navigate & Find** | `fzf`, `zoxide`, `ripgrep` (`rg`) | Fuzzy history/file picker, frecency jump, fast search | ~2 ms (cached) |
| **View & Manage** | `eza`, `bat`, `yazi` | Modern directory listing, syntax file viewer, TUI file & image manager | **0 ms** |
| **Git Power** | `lazygit` (`lg`), `delta` | Interactive Git TUI, syntax-highlighted Git diff (`GIT_PAGER=delta`, `.gitconfig` untouched) | **0 ms** |
| **Ops & Info** | `bottom` (`btm`), `jq`, `fastfetch` | Cross-OS system monitor, JSON processor, on-demand OS/hardware fetch (never runs on login) | **0 ms** |

```bash
# Unix flags (./install.sh or curl ... | bash -s -- <flag>)
--skip yazi,btm    # Skip specific tools (comma-separated, or TERMKIT_SKIP=yazi,btm)
--theme tokyo-night # Optional: apply a curated Ghostty theme (default install leaves themes untouched)
--font nf3         # Optional: install JetBrainsMono Nerd Font v3 or v2 (user-local, ~9.5 MB)
--clean            # Optional: auto-clean duplicate legacy rc hooks (keeps custom env, backed up)
--plain            # Force pure-ASCII (no icons) across all terminals
--no-tools         # Skip installing all 10 optional CLI tools
--no-zsh-plugins   # Skip zsh-autosuggestions & zsh-syntax-highlighting
--no-brew          # Skip auto-installing Homebrew on macOS
--no-install       # Deploy configs & shell hooks only (no downloads)
--shell zsh        # Target one shell: auto | bash | zsh | fish | all
--uninstall        # Remove TermKit hooks & restore disabled prompt lines
--help [-cn]       # Show full usage (add -cn for Chinese)
```

```powershell
# Windows flags (.\install-windows.ps1; for irm | iex use $env:TERMKIT_SKIP="yazi,btm")
-Tier Minimal      # Select tier: Full (default) | Standard | Minimal
-Skip yazi,btm     # Skip specific tools (comma-separated)
-Theme tokyo-night # Optional: apply a curated Windows Terminal theme (default leaves themes untouched)
-Font nf3          # Optional: install JetBrainsMono Nerd Font v3 or v2 & configure WT (~9.5 MB)
-Clean             # Optional: auto-clean duplicate legacy profile hooks (keeps custom env, backed up)
-Plain             # Force pure-ASCII (no icons)
-NoTools           # Skip installing all 10 optional CLI tools
-NoPkgMgr          # Skip auto-bootstrapping Scoop
-NoInstall         # Deploy configs & profiles only
-WslDistro Ubuntu  # Sync a specific WSL distro (-AllWsl for all, -SkipWsl to skip, -InitWsl to run install.sh inside WSL)
-ConfigureGitBash  # Also configure Git Bash
-Uninstall         # Remove TermKit hooks & restore disabled profile lines
```

> **CMD note**: Native `cmd.exe` is not supported by Starship directly; install [Clink](https://chrisant996.github.io/clink/) if you need Starship in CMD.

### Shortcut Cheat Sheet (run `termkit --help` anytime)

> **Safety**: `ls`, `cat`, `cd`, `rm`, `grep`, and `find` remain native; destructive deletes stay `rm -rf` and mutating Git commands stay explicit (`git commit`, `git push`).

| Category | Command | Purpose | Native Fallback |
| :--- | :--- | :--- | :--- |
| **View** | `l [path]` | Compact horizontal multi-column grid | `eza` → `ls -C` / `Format-Wide` |
| | `ll [path]` / `la [path]` | Long list / include dotfiles (human sizes + git status) | `eza` → colored `ls -lh` / `Get-ChildItem` |
| | `lt [-N] [path]` | Directory tree (default 2 levels; supports `lt -3` / `lt 3`) | `eza` → `tree -L` → `find` |
| | `bcat <file>` | Syntax-highlighted copy-safe view (add `-n` for line numbers) | `bat` / `batcat` → `cat` / `Get-Content` |
| | `y [path]` | Interactive file manager & terminal image preview (`q` quits & `cd`s, `Q` stays) | `yazi` (0 ms shell startup cost) |
| | `fm [path]` | Open current directory in system file manager (or file with default app) | macOS `open` / Win & WSL `Explorer` / Linux `xdg-open` |
| **Navigate** | `.. [N]` / `...` | Go up 1 or N dirs (e.g. `.. 3`) / up 2 dirs | Native `cd` |
| | `z <query>` / `zi` | Smart frecency jump / interactive `fzf` picker | Silently skipped if `zoxide` absent |
| | `Ctrl+R` / `Ctrl+T` | Fuzzy history / fuzzy file picker | Native shell search if `fzf` absent |
| **Utility** | `mkcd <dir>` | Create directory and enter it | Native everywhere |
| | `ff <pattern> [dir]` | Fast recursive filename search (optional target dir) | `rg` → `find` / `Get-ChildItem` |
| | `ports [filter]` | List listening TCP ports (e.g. `ports 3000` / `ports node`) | macOS `lsof` / Linux `ss` / Win `Get-NetTCPConnection` |
| | `btm` / `jq` / `fastfetch` | Interactive system monitor / JSON processor / OS & hardware summary | On-demand only (0 ms login/startup cost) |
| **Git** | `gst` / `gd` / `gds` / `glog [-N]` | `status -sb` / `diff` / `--staged` (`delta` highlighted) / graph log (`glog -5`) | Native `git` |
| | `lg` | Interactive Git TUI (stage hunks, branches, conflicts, log) | `lazygit` (0 ms shell startup cost) |
| **CLI** | `termkit --help [-cn]` / `status` / `bench` / `clean` / `mode` / `font` / `theme` / `update` / `refresh` | Cheat sheet / status / latency bench / interactive rc cleaner / icon mode / fonts / themes / update / rebuild cache | Built-in everywhere |

### Optional Terminal Themes (Ghostty & Windows Terminal)

> Default installation **never** modifies your terminal color scheme. Switch anytime via `termkit theme` (with automatic backups and `reset`), or opt in during installation via `--theme <id>` / `-Theme <id>`.

Includes **9 curated palettes** shared across Ghostty and Windows Terminal:
`tokyo-night` · `termius-dark` · `aura` · `one-dark` · `one-light` · `github-dark` · `github-light` · `catppuccin-mocha` · `kanagawa`

```bash
termkit theme list           # List all 9 themes with color swatches
termkit theme tokyo-night    # Apply theme (WT reloads live; Ghostty reloads via Cmd/Ctrl+Shift+,)
termkit theme install-all    # Import all 9 themes for picking in GUI settings
termkit theme reset          # Restore original terminal theme config
```

### Optional Nerd Font Manager (Auto ASCII Fallback)

> Default installation **never** downloads fonts. In `auto` mode, when no Nerd Font is installed (or Windows Terminal has no Nerd Font face configured), TermKit automatically falls back to **pure ASCII** (zero `?` or box glyphs; Ghostty / WezTerm / Termius / SSH keep their built-in icons). Install v3 or v2 on demand anytime (~9.5 MB for 4 core weights, user-local, zero root/admin):

```bash
termkit font list            # Show detected font status & available versions
termkit font nf3             # Install JetBrainsMono Nerd Font v3 & configure WT / Ghostty (recommended)
termkit font nf2             # Install JetBrainsMono Nerd Font v2 (classic BMP icons)
termkit font reset           # Uninstall TermKit-managed fonts & restore terminal font config
```

### One-Click Uninstall & Restore

Every modified file is automatically backed up as `*.bak-<timestamp>`. To uninstall cleanly and restore previously disabled third-party prompt lines:

macOS / Linux / WSL:

```bash
curl -fsSL https://raw.githubusercontent.com/zaynlee-Z/termkit/main/install.sh | bash -s -- --uninstall
```

Windows:

```powershell
.\install-windows.ps1 -Uninstall
```
