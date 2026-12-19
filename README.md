# TermKit

一套轻量、稳定、跨平台的终端一键提效工具箱（**macOS / Linux / WSL / Windows PowerShell 7 / Termius / Ghostty / VS Code**）。

- **开箱即用**：Starship 提示符 + 5 个高实用度单文件 CLI 工具 + 13 个高频快捷命令 + Shell 自动补全/高亮（固定稳定版本，无登录刷屏、无联网更新检查）。
- **绝不破坏系统原语**：`ls`、`cat`、`cd`、`rm`、`grep`、`find` 保持 100% 原生，脚本和 AI 工具发出的命令绝不冲突报错。
- **终端自动兼容**：Ghostty / Termius 等保留完整图标，**macOS 默认终端（`Apple_Terminal`）**与 Linux 控制台自动切换纯 ASCII，零方框乱码。
- **冲突自动处理、一键还原**：自动以可逆方式禁用 `p10k` / `oh-my-posh` / `ZSH_THEME` 等冲突提示符（保留其他插件），所有文件自动 `.bak-*` 备份，随时一键还原。

---

## 一键安装

### macOS / Linux / WSL

```bash
# 先做只读诊断与效果预览（不修改任何文件）
curl -fsSL https://raw.githubusercontent.com/zaynlee-Z/termkit/master/install.sh | bash -s -- --check

# 默认一键到位（全套：Starship + Zsh 补全/高亮 + fzf/zoxide/eza/bat/rg）
curl -fsSL https://raw.githubusercontent.com/zaynlee-Z/termkit/master/install.sh | bash
```

### Windows（PowerShell 7 / 5.1）

```powershell
# 默认一键到位（通过 winget 或 scoop 自动装齐，缺包自动降级）
irm https://raw.githubusercontent.com/zaynlee-Z/termkit/master/install-windows.ps1 | iex
```

---

## 三档模式与常用参数

默认一键全装；如在无网、无权限或轻量 VPS 上想降级，直接加参数即可（所有工具缺失均自动降级到系统原生命令，零报错）：

| 档位 | Unix 参数 | Windows 参数 | 包含内容 | 适用场景 |
| :--- | :--- | :--- | :--- | :--- |
| **全套（默认）** | `--full` | `-Tier Full` | Starship + Shell 手感/Zsh 插件 + `fzf` `zoxide` `eza` `bat` `rg` + 快捷命令 | 日常主力机（Mac / Win / WSL / Linux） |
| **标准** | `--standard` | `-Tier Standard` | Starship + Shell 手感/Zsh 插件 + `fzf` `zoxide` + 快捷命令 | 轻量开发环境（已有 `eza/bat/rg` 仍自动启用） |
| **极简** | `--minimal` | `-Tier Minimal` | 仅 Starship + 零依赖 Shell 手感 + 快捷命令（纯原生降级） | 裸机 VPS / 容器 / Termius 应急服务器 |

其他常用参数：

```bash
# Unix (./install.sh 或 curl ... | bash -s -- <参数>)
--plain            # 全终端强制纯 ASCII 无图标
--no-tools         # 不安装 5 个可选 CLI 工具（仅装 Starship 与配置）
--no-zsh-plugins   # 不安装 Zsh 自动建议/语法高亮插件
--no-install       # 不下载任何二进制/插件，只部署配置与 Hook
--shell zsh        # 只配置指定 Shell（auto | bash | zsh | fish | all）
--uninstall        # 一键卸载并恢复被禁用的旧提示符行
--help             # 查看完整帮助
```

```powershell
# Windows (.\install-windows.ps1)
-Plain             # 强制纯 ASCII 无图标
-NoTools           # 不安装可选 CLI 工具
-NoInstall         # 只部署配置与 Profile
-WslDistro Ubuntu  # 指定同步到某个 WSL 发行版（-AllWsl 同步全部，-SkipWsl 跳过）
-InitWsl           # 顺便在 WSL 内执行 install.sh
-ConfigureGitBash  # 顺便配置 Git Bash
-Uninstall         # 一键卸载并恢复旧 Profile 提示符行
```

> **无 root 权限说明**：Linux 非 root 用户自动将二进制安装到 `~/.local/bin`，无需 `sudo`。  
> **关于 CMD**：Starship 不支持原生 `cmd.exe`，如需在 CMD 中使用请先安装 [Clink](https://chrisant996.github.io/clink/)。

---

## 快捷命令速查（终端内输入 `tkhelp` 随时查看）

> **注意事项**：系统原语 `ls` / `cat` / `cd` / `rm` / `grep` / `find` 均未改动；高危删除仍是原生 `rm -rf`，Git 写操作仍是原生 `git commit` / `git push`。

| 分类 | 命令 | 作用 | 无现代工具时的自动降级 |
| :--- | :--- | :--- | :--- |
| **查看** | `ll [路径]` | 详情列表（人类可读大小 + Git 状态） | `eza` → 彩色 `ls -lh` / `Get-ChildItem` |
| | `la [路径]` | 详情列表（含隐藏文件） | `eza` → 彩色 `ls -lAh` / `Get-ChildItem -Force` |
| | `lt [路径]` | 2 层目录树（防 `node_modules` 刷屏） | `eza` → `tree -L 2` → `find` |
| | `bcat <文件>` | 语法高亮查看（无行号边框，SSH 复制不串行；加 `-n` 显示行号） | `bat` / `batcat` → `cat` / `Get-Content` |
| **导航** | `..` / `...` | 返回上 1 级 / 上 2 级目录 | 原生 `cd` |
| | `z <关键词>` / `zi` | 智能目录跳转 / `fzf` 交互选择目录 | `zoxide` 未装时静默跳过 |
| | `Ctrl+R` / `Ctrl+T` | 模糊搜索历史命令 / 模糊选文件 | `fzf` 未装时回退原生搜索 |
| **实用** | `mkcd <目录>` | 创建目录并立即进入 | 全平台原生 |
| | `ff <关键词>` | 按文件名快速递归查找 | `rg` → `find` / `Get-ChildItem` |
| | `ports` | 查看本机监听 TCP 端口 | macOS `lsof` / Linux `ss` / Win `Get-NetTCPConnection` |
| **Git 只读** | `gst` | `git status -sb` | 原生 `git` |
| | `gd` / `gds` | `git diff` / `git diff --staged` | 原生 `git` |
| | `glog` | 紧凑提交图（最近 20 条） | 原生 `git` |
| **帮助** | `tkhelp` | 在终端内直接打印本速查表 | 全平台内置 |

---

## 一键恢复与备份

每次修改配置前都会自动生成时间戳备份（如 `~/.zshrc.bak-20261219-214000`、`~/.config/starship.toml.bak-*`）。

如需完全卸载并恢复之前被禁用的第三方提示符框架：

```bash
# macOS / Linux / WSL
curl -fsSL https://raw.githubusercontent.com/zaynlee-Z/termkit/master/install.sh | bash -s -- --uninstall
```

```powershell
# Windows
.\install-windows.ps1 -Uninstall
```
