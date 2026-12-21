# TermKit ultra-slim PowerShell loader (~/.config/termkit/init.ps1)
# Pure ASCII for PowerShell 5.1 & 7. Zero PATH scans, zero registry reads, zero subprocesses on warm start.

if ($Host.Name -eq 'Windows PowerShell ISE Host') { return }
$_tkUtf8 = [System.Text.UTF8Encoding]::new($false)
try { [Console]::OutputEncoding = $_tkUtf8 } catch {}
$OutputEncoding = $_tkUtf8

$_tkCacheDir = if ($env:LOCALAPPDATA) { [IO.Path]::Combine($env:LOCALAPPDATA, "termkit\cache") } else { [IO.Path]::Combine($HOME, ".cache\termkit\init") }
$_tkBundle = [IO.Path]::Combine($_tkCacheDir, "bundle.ps1")

if (-not [IO.File]::Exists($_tkBundle)) {
    $_tkBuilder = [IO.Path]::Combine($HOME, ".config\termkit\build-cache.ps1")
    if ([IO.File]::Exists($_tkBuilder)) { & $_tkBuilder }
}

if ([IO.File]::Exists($_tkBundle)) {
    . $_tkBundle
}

# Per-window dynamic font/icon routing (pure in-memory env check, 0 disk I/O)
$_tkCfgHome = [IO.Path]::Combine($HOME, ".config")
$_tkFm = if ($env:TERMKIT_PLAIN -eq "1") { "plain" }
    elseif ($env:TERM_PROGRAM -in @("ghostty", "WezTerm")) { "nf3" }
    elseif ($env:TERM_PROGRAM -eq "Termius") { "nf2" }
    elseif ($script:_tkCachedFontMode) { $script:_tkCachedFontMode }
    else { "nf2" }

if ($_tkFm -in @("plain", "auto-plain")) {
    if ($_tkFm -eq "auto-plain") { $env:TERMKIT_AUTO_PLAIN = "1" } else { Remove-Item Env:TERMKIT_AUTO_PLAIN -ErrorAction SilentlyContinue }
    Remove-Item Env:EZA_ICONS_AUTO -ErrorAction SilentlyContinue
    $env:STARSHIP_CONFIG = if ($script:_tkCachedPlainCfg) { $script:_tkCachedPlainCfg } else { [IO.Path]::Combine($_tkCfgHome, "starship.plain.toml") }
}
elseif ($_tkFm -eq "nf3") {
    Remove-Item Env:TERMKIT_AUTO_PLAIN -ErrorAction SilentlyContinue
    $env:STARSHIP_CONFIG = [IO.Path]::Combine($_tkCfgHome, "starship.toml")
}
else {
    Remove-Item Env:TERMKIT_AUTO_PLAIN -ErrorAction SilentlyContinue
    $env:STARSHIP_CONFIG = [IO.Path]::Combine($_tkCfgHome, "starship.toml")
    if (-not $env:EZA_CONFIG_DIR -and $script:_tkCachedEzaDir) {
        $env:EZA_CONFIG_DIR = $script:_tkCachedEzaDir
    }
}
Remove-Variable _tkCacheDir, _tkBundle, _tkBuilder, _tkCfgHome, _tkFm, _tkUtf8 -ErrorAction SilentlyContinue
