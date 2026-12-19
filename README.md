# TermKit

[中文](#中文) | [English](#english)

---

## 中文

一套轻量、稳定、跨平台的终端一键提效工具箱（**macOS / Linux / WSL / Windows PowerShell 7 & 5.1 / Termius / Ghostty / VS Code**），无论是全新裸机还是已有旧配置，都支持**一键替换与一键还原**。

- **全系统开箱即用**：Starship 提示符 + 6 个固定稳定版 CLI 工具（`fzf` / `zoxide` / `eza` / `bat` / `rg` / `yazi`）+ 15 个高频快捷命令 + Shell 自动补全/高亮；无登录刷屏、无联网更新检查。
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
| **全套（默认）** | `--full` | `-Tier Full` | Starship + Shell 手感/Zsh 插件 + `fzf` `zoxide` `eza` `bat` `rg` `yazi` + 快捷命令 | 日常主力机（新机/旧机通用） |
| **标准** | `--standard` | `-Tier Standard` | Starship + Shell 手感/Zsh 插件 + `fzf` `zoxide` + 快捷命令 | 轻量环境（已有 `eza/bat/rg` 仍自动启用） |
| **极简** | `--minimal` | `-Tier Minimal` | 仅 Starship + 零依赖 Shell 手感 + 快捷命令（纯原生降级） | 裸机 VPS / 容器 / Termius 应急 |

```bash
# Unix 常用参数（本地 ./install.sh 或 curl ... | bash -s -- <参数>）
--plain            # 全终端强制纯 ASCII 无图标
--no-tools         # 不安装 5 个可选 CLI 工具
--no-zsh-plugins   # 不安装 Zsh 自动建议/语法高亮插件
--no-brew          # macOS 不自动安装 Homebrew
--no-install       # 不下载任何二进制，只部署配置与 Hook
--shell zsh        # 只配置指定 Shell（auto | bash | zsh | fish | all）
--uninstall        # 一键卸载并还原被禁用的旧提示符行
--help             # 查看完整帮助
```

```powershell
# Windows 常用参数（.\install-windows.ps1）
-Tier Minimal      # 切换档位：Full (默认) | Standard | Minimal
-Plain             # 强制纯 ASCII 无图标
-NoTools           # 不安装 5 个可选 CLI 工具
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
| | `lt [路径]` | 2 层目录树（防 `node_modules` 刷屏） | `eza` → `tree -L 2` → `find` |
| | `bcat <文件>` | 语法高亮查看（无行号边框，方便 SSH 拖选复制；`-n` 显行号） | `bat` / `batcat` → `cat` / `Get-Content` |
| | `y [路径]` | 交互式文件管理 + 终端看图（按 `q` 退出并自动 `cd` 到当前目录，`Q` 不切换） | `yazi`（仅调用时启动，0 开壳开销） |
| **导航** | `..` / `...` | 返回上 1 级 / 上 2 级目录 | 原生 `cd` |
| | `z <词>` / `zi` | 智能目录跳转 / `fzf` 交互选目录 | `zoxide` 未装时静默跳过 |
| | `Ctrl+R` / `Ctrl+T` | 模糊搜历史命令 / 模糊选文件 | `fzf` 未装时回退原生搜索 |
| **实用** | `mkcd <目录>` | 建目录并立即进入 | 全平台原生 |
| | `ff <词>` | 按文件名快速递归搜索 | `rg` → `find` / `Get-ChildItem` |
| | `ports` | 查看本机监听 TCP 端口 | macOS `lsof` / Linux `ss` / Win `Get-NetTCPConnection` |
| **Git 只读** | `gst` / `gd` / `gds` / `glog` | `status -sb` / `diff` / `diff --staged` / 20 条紧凑提交图 | 原生 `git` |
| **帮助与管理** | `termkit --help [-cn]` / `status` / `mode` / `update` / `refresh` | 中英文速查 / 状态 / 切模式 / 手动更新 / 清缓存 | 全平台内置 |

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

- **Out-of-the-Box Setup**: Starship prompt + 6 pinned stable CLI tools (`fzf`, `zoxide`, `eza`, `bat`, `ripgrep`, `yazi`) + 15 curated shortcuts + shell autosuggestions/highlighting. Zero login banners, zero network update checks on startup.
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
| **Full (default)** | `--full` | `-Tier Full` | Starship + shell ergonomics/Zsh plugins + `fzf`, `zoxide`, `eza`, `bat`, `rg`, `yazi` + shortcuts | Daily workstations (fresh or existing) |
| **Standard** | `--standard` | `-Tier Standard` | Starship + shell ergonomics/Zsh plugins + `fzf`, `zoxide` + shortcuts | Lightweight dev boxes (auto-uses existing `eza/bat/rg`) |
| **Minimal** | `--minimal` | `-Tier Minimal` | Starship + zero-dependency shell ergonomics + shortcuts (native fallbacks) | Minimal VPS / containers / jump hosts |

```bash
# Unix flags (./install.sh or curl ... | bash -s -- <flag>)
--plain            # Force pure-ASCII (no icons) across all terminals
--no-tools         # Skip installing the 5 optional CLI tools
--no-zsh-plugins   # Skip zsh-autosuggestions & zsh-syntax-highlighting
--no-brew          # Skip auto-installing Homebrew on macOS
--no-install       # Deploy configs & shell hooks only (no downloads)
--shell zsh        # Target one shell: auto | bash | zsh | fish | all
--uninstall        # Remove TermKit hooks & restore disabled prompt lines
--help             # Show full usage
```

```powershell
# Windows flags (.\install-windows.ps1)
-Tier Minimal      # Select tier: Full (default) | Standard | Minimal
-Plain             # Force pure-ASCII (no icons)
-NoTools           # Skip installing the 5 optional CLI tools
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
| | `lt [path]` | Shallow 2-level directory tree | `eza` → `tree -L 2` → `find` |
| | `bcat <file>` | Syntax-highlighted copy-safe view (add `-n` for line numbers) | `bat` / `batcat` → `cat` / `Get-Content` |
| | `y [path]` | Interactive file manager & terminal image preview (`q` quits & `cd`s, `Q` stays) | `yazi` (0 ms shell startup cost) |
| **Navigate** | `..` / `...` | Go up 1 / 2 directories | Native `cd` |
| | `z <query>` / `zi` | Smart frecency jump / interactive `fzf` picker | Silently skipped if `zoxide` absent |
| | `Ctrl+R` / `Ctrl+T` | Fuzzy history / fuzzy file picker | Native shell search if `fzf` absent |
| **Utility** | `mkcd <dir>` | Create directory and enter it | Native everywhere |
| | `ff <pattern>` | Fast recursive filename search | `rg` → `find` / `Get-ChildItem` |
| | `ports` | List listening TCP ports | macOS `lsof` / Linux `ss` / Win `Get-NetTCPConnection` |
| **Git (RO)** | `gst` / `gd` / `gds` / `glog` | `status -sb` / `diff` / `diff --staged` / 20-commit graph log | Native `git` |
| **CLI** | `termkit --help [-cn]` / `status` / `mode` / `update` / `refresh` | Cheat sheet / status / mode / manual update / clear cache | Built-in everywhere |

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
