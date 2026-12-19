# TermKit · Starship Terminal Config

一套轻量、跨平台、开箱即用的 Starship 终端提示符工具箱，适用于：

- **macOS**：Zsh（默认）/ Bash / Fish（支持 Apple Silicon & Intel，优先 Homebrew，无 root 回退 `~/.local/bin`）
- **Linux / WSL**：Ubuntu / Debian / CentOS / Arch 等，Bash / Zsh / Fish（支持普通用户无 `sudo` 本地安装）
- **Windows**：PowerShell 7（`pwsh`）、Windows PowerShell 5.1、WSL 同步、可选 Git Bash
- **终端软件**：Termius（原生支持默认配置）、Windows Terminal、iTerm2、macOS Terminal.app、VS Code 集成终端

> 不提交任何可执行二进制，不入侵 Termius 等终端软件本体；所有文件修改前均自动生成时间戳备份，并支持幂等更新与一键卸载。

## 风格与预设

- **默认配置（`starship.toml`）**：标准 ANSI 16 色（自动适配浅/深色主题）、无方括号、两行布局、第二行 `>` / `<`（支持 Vim 模式）、模块间双空格、仅 SSH 时显示 `@hostname`；包含 12 个 Nerd Font 图标（Termius / Ghostty 及常见 Nerd Font 终端开箱即用）。
- **纯 ASCII 无图标预设（`starship.plain.toml`）**：零图标、零特殊字体依赖，任何系统的默认字体均无方框乱码。安装默认版时会自动附带该文件，并在检测到 **macOS 默认终端（`Apple_Terminal`）** 或 **Linux 纯文本控制台（`TERM=linux`）** 时自动切换为纯 ASCII，Ghostty 等现代终端仍保留完整图标；也可通过 `--plain` / `-Plain` 强制全终端纯 ASCII。

---

## 一键诊断 / 预览与安装

### macOS / Linux / WSL

先做**只读诊断与效果预览**（不改任何本地文件，适合在 macOS 默认终端 vs Ghostty 中对比图标兼容性）：

```bash
curl -fsSL https://raw.githubusercontent.com/zaynlee-Z/termkit/master/install.sh | bash -s -- --check
```

确认后一键安装：

```bash
# 默认（Nerd Font / Termius / Ghostty 推荐）
curl -fsSL https://raw.githubusercontent.com/zaynlee-Z/termkit/master/install.sh | bash

# 纯 ASCII 无图标版（macOS 默认终端等任意默认字体零乱码）
curl -fsSL https://raw.githubusercontent.com/zaynlee-Z/termkit/master/install.sh | bash -s -- --plain
```

### Windows（PowerShell 7 / PowerShell 5.1）

```powershell
# 默认
irm https://raw.githubusercontent.com/zaynlee-Z/termkit/master/install-windows.ps1 | iex

# 纯 ASCII 无图标版
$env:TERMKIT_PLAIN = "1"; irm https://raw.githubusercontent.com/zaynlee-Z/termkit/master/install-windows.ps1 | iex
```

---

## 本地克隆安装

### macOS / Linux / WSL / Git Bash

```bash
chmod +x install.sh
./install.sh
```

常用参数：

```bash
./install.sh --check               # 只读诊断当前终端环境并预览两种预设效果
./install.sh --plain               # 使用纯 ASCII 无图标配置
./install.sh --shell zsh           # 仅配置指定 Shell（auto|bash|zsh|fish|all）
./install.sh --no-install          # 仅部署配置与 Shell Hook，不安装 starship 二进制
./install.sh --uninstall           # 移除写入 Shell rc 的托管块（自动备份）
```

> 保留了 `install-linux.sh` 作为兼容包装脚本，直接转发到 `install.sh`。

安装行为：

1. 自动备份并写入 `${XDG_CONFIG_HOME:-$HOME/.config}/starship.toml`；
2. 未安装 Starship 时：macOS 优先使用 `brew install starship`，其余环境或无 `sudo` 时安装到 `~/.local/bin`（root 用户安装到 `/usr/local/bin`）；
3. 自动检测并配置 `zsh`（`~/.zshrc`）、`bash`（`~/.bashrc`，macOS 与 Git Bash 同步处理 `~/.bash_profile`）、`fish`（`config.fish`），所有 Hook 均包含交互式终端与 `TERM != dumb` 防护。

### Windows

在本目录打开 PowerShell 7（或 PowerShell 5.1）：

```powershell
Set-ExecutionPolicy -Scope Process Bypass
.\install-windows.ps1
```

常用参数：

```powershell
.\install-windows.ps1 -InstallStarship          # 自动通过 winget 或 scoop 安装 Starship
.\install-windows.ps1 -Plain                    # 使用纯 ASCII 无图标配置
.\install-windows.ps1 -WslDistro Ubuntu-24.04   # 指定同步到某个 WSL 发行版
.\install-windows.ps1 -AllWsl                   # 同步到所有有效 WSL 发行版（自动过滤 docker-desktop）
.\install-windows.ps1 -InitWsl                  # 若 WSL 内未装 Starship，自动在 WSL 内执行 install.sh
.\install-windows.ps1 -SkipWsl                  # 只配置 Windows，不操作 WSL
.\install-windows.ps1 -ConfigureGitBash         # 可选：同步配置 Git Bash 的 ~/.bashrc
.\install-windows.ps1 -Uninstall                # 移除写入 PowerShell profile 的托管块
```

> **关于 CMD**：Starship 官方不支持原生 `cmd.exe`，如需在 CMD 中使用请先安装 [Clink](https://chrisant996.github.io/clink/)。

---

## 备份、恢复与卸载

- 每次修改 `starship.toml` 或 Shell 配置文件前，都会生成时间戳备份：
  ```text
  starship.toml.bak-20261219-204600
  .zshrc.bak-20261219-204600
  Microsoft.PowerShell_profile.ps1.bak-20261219-204600
  ```
- **恢复配置**：将对应 `.bak-*` 文件覆盖回原文件即可。
- **干净卸载**：运行 `./install.sh --uninstall` 或 `.\install-windows.ps1 -Uninstall`，脚本会移除 `# >>> termkit-starship >>>` 托管块并保留备份。
