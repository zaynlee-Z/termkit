# Starship terminal configuration

一套轻量的 Starship 配置，适用于：

- Windows PowerShell 7（`pwsh`）
- Windows PowerShell 5.1（`powershell.exe`）
- WSL Ubuntu / Debian
- 原生 Ubuntu / Debian
- Bash / Fish

## 说明

这个目录包含配置和安装脚本，不把 Starship 可执行文件提交到 GitHub。脚本会安装或调用本机已有的 Starship，并把 `starship.toml` 写入当前用户的配置目录。

当前风格：

- Starship 默认模块配色，接近 Bracketed Segments 预设
- 无可见方括号
- 图标与内容一个空格
- 模块之间两个英文空格
- 两行布局，第二行是 `>`
- 不修改 Termius 应用本身

## Windows

在本目录运行：

```powershell
Set-ExecutionPolicy -Scope Process Bypass
.\install-windows.ps1
```

如果需要自动通过 `winget` 或 `scoop` 安装 Starship：

```powershell
.\install-windows.ps1 -InstallStarship
```

指定 WSL 发行版：

```powershell
.\install-windows.ps1 -WslDistro Ubuntu-24.04
.\install-windows.ps1 -WslDistro Debian
```

只配置 Windows，不写入 WSL：

```powershell
.\install-windows.ps1 -SkipWsl
```

脚本会处理 `pwsh`、`powershell.exe` 的 profile，并自动备份旧配置。

## Ubuntu / Debian / WSL 内部

在 Linux 终端中运行：

```bash
chmod +x install-linux.sh
./install-linux.sh
```

脚本会：

1. 备份并写入 `~/.config/starship.toml`；
2. Starship 不存在时使用官方安装脚本安装；
3. 配置 Bash；
4. 如果已安装 Fish，则配置 Fish。

## 恢复

每次替换前都会生成类似下面的备份：

```text
starship.toml.bak-20261219-161509
```

把备份文件复制回 `~/.config/starship.toml` 即可恢复。
