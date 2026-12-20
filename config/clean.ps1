# TermKit Interactive Profile Cleaner for Windows (PowerShell 5.1 & 7, Pure ASCII)
# Uses official PowerShell AST Parser to split top-level statements safely,
# classifies KEEP / SLOW / DROP blocks, validates syntax before write, and supports 1-click restore.
# Standalone on-demand script (0 ms shell startup overhead).

param(
    [string]$Action = "",
    [string]$SubArg = "",
    [string]$ProfilePath = ""
)

$ErrorActionPreference = "Stop"

$cfgHome = [IO.Path]::Combine($HOME, ".config")
$tkDir = [IO.Path]::Combine($cfgHome, "termkit")
$lastCleanFile = [IO.Path]::Combine($tkDir, "clean-last.txt")
$markerStart = "# >>> termkit-starship >>>"
$markerEnd = "# <<< termkit-starship <<<"

function Read-TextWithEncoding([string]$Path) {
    $sr = [IO.StreamReader]::new($Path, [Text.UTF8Encoding]::new($false), $true)
    try {
        $content = $sr.ReadToEnd()
        $enc = $sr.CurrentEncoding
    }
    finally {
        $sr.Dispose()
    }
    return @{ Content = $content; Encoding = $enc }
}

function Resolve-TargetProfile {
    if ($ProfilePath) { return $ProfilePath }
    if ($PROFILE -and ($PROFILE -is [string])) { return $PROFILE }
    $docs = [Environment]::GetFolderPath("MyDocuments")
    if ([string]::IsNullOrWhiteSpace($docs)) { $docs = [IO.Path]::Combine($HOME, "Documents") }
    $sub = if ($PSVersionTable.PSVersion.Major -ge 7) { "PowerShell" } else { "WindowsPowerShell" }
    return [IO.Path]::Combine($docs, "$sub\Microsoft.PowerShell_profile.ps1")
}

function Restore-LastClean {
    if (-not [IO.File]::Exists($lastCleanFile)) {
        Write-Host "No clean backup record found ($lastCleanFile)."
        return
    }
    $lines = [IO.File]::ReadAllLines($lastCleanFile)
    $restored = 0
    foreach ($ln in $lines) {
        if ([string]::IsNullOrWhiteSpace($ln)) { continue }
        $p = $ln.Split("|")
        if ($p.Count -lt 2) { continue }
        $orig = $p[0]
        $bak = $p[1]
        if ([IO.File]::Exists($bak)) {
            Copy-Item -LiteralPath $bak -Destination $orig -Force
            Write-Host "Restored: $orig"
            Write-Host "  From  : $bak"
            $restored++
        }
        else {
            Write-Warning "Backup file missing: $bak"
        }
    }
    if ($restored -gt 0) {
        $builder = [IO.Path]::Combine($tkDir, "build-cache.ps1")
        if ([IO.File]::Exists($builder)) { try { & $builder } catch {} }
        Write-Host "Restore complete. Reopen PowerShell to take effect."
    }
}

function Clean-TermKitBackups([string]$Mode) {
    $keep = if ($Mode -in @("all", "--all", "-all", "-a")) { 0 } else { 1 }
    $docs = [Environment]::GetFolderPath("MyDocuments")
    if ([string]::IsNullOrWhiteSpace($docs)) { $docs = [IO.Path]::Combine($HOME, "Documents") }

    $targets = New-Object System.Collections.Generic.List[string]
    $targets.Add([IO.Path]::Combine($cfgHome, "starship.toml"))
    $targets.Add([IO.Path]::Combine($docs, "PowerShell\Microsoft.PowerShell_profile.ps1"))
    $targets.Add([IO.Path]::Combine($docs, "WindowsPowerShell\Microsoft.PowerShell_profile.ps1"))
    $targets.Add([IO.Path]::Combine($docs, "PowerShell\Microsoft.VSCode_profile.ps1"))
    $targets.Add([IO.Path]::Combine($HOME, ".bashrc"))
    if ($env:USERPROFILE) { $targets.Add([IO.Path]::Combine($env:USERPROFILE, "scoop\persist\windows-terminal\settings\settings.json")) }
    if ($env:SCOOP) { $targets.Add([IO.Path]::Combine($env:SCOOP, "persist\windows-terminal\settings\settings.json")) }
    if ($env:LOCALAPPDATA) {
        $pkgDir = [IO.Path]::Combine($env:LOCALAPPDATA, "Packages")
        if ([IO.Directory]::Exists($pkgDir)) {
            Get-ChildItem -LiteralPath $pkgDir -Filter "Microsoft.WindowsTerminal*" -Directory -ErrorAction SilentlyContinue | ForEach-Object {
                $targets.Add([IO.Path]::Combine($_.FullName, "LocalState\settings.json"))
            }
        }
        $targets.Add([IO.Path]::Combine($env:LOCALAPPDATA, "Microsoft\Windows Terminal\settings.json"))
    }

    $removed = 0
    $kept = 0
    $seenDirs = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($t in $targets) {
        if (-not $t -or -not $seenDirs.Add($t)) { continue }
        $dir = Split-Path -Parent $t
        $leaf = Split-Path -Leaf $t
        if (-not [IO.Directory]::Exists($dir)) { continue }
        $baks = @(Get-ChildItem -LiteralPath $dir -File -ErrorAction SilentlyContinue |
            Where-Object { $_.Name -like "$leaf.bak-20*" -or $_.Name -like "$leaf.bak-clean-20*" -or $_.Name -like "$leaf.bak-fnm*" } |
            Sort-Object LastWriteTimeUtc -Descending)
        $idx = 0
        foreach ($b in $baks) {
            $idx++
            if ($idx -le $keep) {
                $kept++
            }
            else {
                Remove-Item -LiteralPath $b.FullName -Force -ErrorAction SilentlyContinue
                $removed++
            }
        }
    }
    if ($keep -eq 0) {
        Write-Host "Removed $removed TermKit backup file(s) (deleted all)."
    }
    else {
        Write-Host "Removed $removed old TermKit backup file(s) (kept $kept latest; run 'termkit clean backups all' to delete all)."
    }
}

$req = $Action.Trim().ToLowerInvariant()
if ($req -in @("backups", "backup", "bak", "prune")) {
    Clean-TermKitBackups $SubArg.Trim().ToLowerInvariant()
    return
}
if ($req -in @("restore", "--restore", "-restore", "undo")) {
    Restore-LastClean
    return
}
if ($req -in @("-h", "--help", "help")) {
    Write-Host "Usage: termkit clean [auto|all|preview|backups [all]|restore]"
    Write-Host "  (no args)     Interactive block-level cleanup (recommended)"
    Write-Host "  auto          Non-interactive: apply recommended (keep env/custom, drop duplicates)"
    Write-Host "  all           Non-interactive: pure minimal template (TermKit block only)"
    Write-Host "  preview       Read-only: show detected blocks without changing anything"
    Write-Host "  backups [all] Clean old *.bak-* files (keeps 1 newest per file, or 'all' deletes all)"
    Write-Host "  restore       Restore the exact profile backed up by the last clean"
    return
}

$target = Resolve-TargetProfile
if (-not [IO.File]::Exists($target)) {
    Write-Host "Profile file does not exist yet: $target"
    return
}

$info = Read-TextWithEncoding $target
$rawText = $info.Content
$origEnc = $info.Encoding
$allLines = $rawText -split "\r?\n"

# Locate TermKit marker block range (1-based line numbers)
$tkStartLine = -1
$tkEndLine = -1
for ($i = 0; $i -lt $allLines.Count; $i++) {
    if ($allLines[$i] -eq $markerStart -and $tkStartLine -lt 0) { $tkStartLine = $i + 1 }
    if ($allLines[$i] -eq $markerEnd -and $tkStartLine -gt 0) { $tkEndLine = $i + 1; break }
}
if ($tkStartLine -gt 0 -and $tkEndLine -lt 0) {
    # Unterminated legacy marker block (treat until EOF)
    $tkEndLine = $allLines.Count
}

$tkBlockText = if ($tkStartLine -gt 0) {
    ($allLines[($tkStartLine - 1)..($tkEndLine - 1)] -join "`r`n").TrimEnd()
}
else {
    "$markerStart`r`n`$_tkInit = Join-Path `$HOME `".config\termkit\init.ps1`"; if (Test-Path -LiteralPath `$_tkInit) { . `$_tkInit }`r`n$markerEnd"
}
if (-not $tkBlockText.Contains($markerEnd)) {
    $tkBlockText = $tkBlockText + "`r`n" + $markerEnd
}

# Build text outside TermKit block for official PowerShell AST parsing
$nonTkLines = New-Object System.Collections.Generic.List[string]
for ($i = 0; $i -lt $allLines.Count; $i++) {
    $lnNum = $i + 1
    if ($tkStartLine -gt 0 -and $lnNum -ge $tkStartLine -and $lnNum -le $tkEndLine) {
        $nonTkLines.Add("")
    }
    else {
        $nonTkLines.Add($allLines[$i])
    }
}
$nonTkText = $nonTkLines -join "`r`n"

$tokens = $null
$parseErrors = $null
$ast = [System.Management.Automation.Language.Parser]::ParseInput($nonTkText, [ref]$tokens, [ref]$parseErrors)

if ($parseErrors -and $parseErrors.Count -gt 0) {
    Write-Warning "Existing profile has PowerShell syntax error(s); cannot safely parse blocks."
    foreach ($e in $parseErrors) { Write-Host "  Line $($e.Extent.StartLineNumber): $($e.Message)" }
    Write-Host "Use 'termkit clean all' for a fresh minimal profile (original will be backed up)."
    if ($req -notin @("all", "--all", "-all")) { return }
}

function Classify-Statement([string]$Code) {
    $flat = ($Code -replace "\r?\n", " ").Trim()
    if ($flat -match '(?i)(starship(\.exe)?[''"]?\s+init\s+powershell|\$starship\w*\s+init\s+powershell|^\$starship\w*\s*=)') {
        return @{ Tag = "DROP"; Reason = "duplicate starship"; Rec = $false }
    }
    if ($flat -match '(?i)zoxide(\.exe)?[''"]?\s+init\s+powershell') {
        return @{ Tag = "DROP"; Reason = "duplicate zoxide"; Rec = $false }
    }
    if ($flat -match '(?i)(oh-my-posh\s+init|Set-PoshPrompt)') {
        return @{ Tag = "DROP"; Reason = "conflicting prompt"; Rec = $false }
    }
    if ($flat -match '(?i)^function\s+(global:)?prompt\b') {
        return @{ Tag = "DROP"; Reason = "old custom prompt"; Rec = $false }
    }
    if ($flat -match '(?i)^function\s+(global:)?(l|ll|la|lt|bcat)\b' -and $flat -match '(?i)\b(lsd|eza|bat)\b') {
        return @{ Tag = "DROP"; Reason = "duplicate listing alias"; Rec = $false }
    }
    if ($flat -match '(?i)(Set-PSReadLineOption|Set-PSReadLineKeyHandler)' -and $flat -notmatch '(?i)^function\s+' -and $flat -notmatch '(?i)\$env:') {
        return @{ Tag = "DROP"; Reason = "duplicate PSReadLine"; Rec = $false }
    }
    if ($flat -match '(?i)(fnm\s+env|\bconda\b|conda-hook|\bnvm\b|\bpyenv\b|\brbenv\b|Import-Module\s+(PSReadLine|Terminal-Icons|posh-git|oh-my-posh))') {
        return @{ Tag = "SLOW"; Reason = "heavy startup hook (check)"; Rec = $true }
    }
    return @{ Tag = "KEEP"; Reason = "env / custom"; Rec = $true }
}

function Summarize-Code([string]$Code) {
    $fnMatches = [Regex]::Matches($Code, '(?im)^\s*function\s+(?:global:)?([^\s\{\(]+)')
    if ($fnMatches.Count -gt 0) {
        $names = @($fnMatches | ForEach-Object { $_.Groups[1].Value })
        return "function " + ($names -join ", ")
    }
    foreach ($l in ($Code -split "\r?\n")) {
        $t = $l.Trim()
        if ($t -and -not $t.StartsWith("#")) {
            if ($t.Length -gt 64) { return $t.Substring(0, 64) + "..." }
            return $t
        }
    }
    $first = ($Code -split "\r?\n" | Where-Object { $_.Trim() } | Select-Object -First 1)
    if (-not $first) { return "(comment)" }
    $first = $first.Trim()
    if ($first.Length -gt 64) { return $first.Substring(0, 64) + "..." }
    return $first
}

# Build contiguous logical blocks from top-level AST statements (preserving leading comments)
$rawBlocks = New-Object System.Collections.Generic.List[object]
$stmts = @()
if ($ast -and $ast.EndBlock -and $ast.EndBlock.Statements) {
    $stmts = @($ast.EndBlock.Statements)
}

$prevEnd = 0
foreach ($st in $stmts) {
    $sLine = $st.Extent.StartLineNumber
    $eLine = $st.Extent.EndLineNumber

    # Attach immediately preceding contiguous comment lines (skipping blank lines / TermKit block)
    $startAttach = $sLine
    for ($l = $sLine - 1; $l -gt $prevEnd; $l--) {
        if ($tkStartLine -gt 0 -and $l -ge $tkStartLine -and $l -le $tkEndLine) { break }
        $txt = $allLines[$l - 1].Trim()
        if ($txt.StartsWith("#")) { $startAttach = $l }
        else { break }
    }

    $slice = ($allLines[($startAttach - 1)..($eLine - 1)] -join "`r`n")
    $cls = Classify-Statement $st.Extent.Text
    $rawBlocks.Add([PSCustomObject]@{
        StartLine = $startAttach
        EndLine   = $eLine
        Tag       = $cls.Tag
        Reason    = $cls.Reason
        Rec       = $cls.Rec
        Code      = $slice
    })
    $prevEnd = $eLine
}

# Merge adjacent blocks with identical Tag & Reason (keeps list concise, e.g. jdk8/11/21 together)
$blocks = New-Object System.Collections.Generic.List[object]
foreach ($b in $rawBlocks) {
    if ($blocks.Count -gt 0) {
        $last = $blocks[$blocks.Count - 1]
        $gapHasNonBlank = $false
        if ($b.StartLine - $last.EndLine -gt 2) { $gapHasNonBlank = $true }
        if (-not $gapHasNonBlank -and $last.Tag -eq $b.Tag -and $last.Reason -eq $b.Reason) {
            $sep = if ($b.StartLine - $last.EndLine -gt 1) { "`r`n`r`n" } else { "`r`n" }
            $last.Code = $last.Code + $sep + $b.Code
            $last.EndLine = $b.EndLine
            continue
        }
    }
    $blocks.Add($b)
}

if ($blocks.Count -eq 0 -and $req -notin @("all", "--all", "-all")) {
    Write-Host "Profile is already clean (no blocks outside TermKit): $target"
    return
}

Write-Host "Profile: $target"
Write-Host ("Found {0} block(s) outside TermKit:" -f $blocks.Count)
Write-Host ""
$idx = 0
foreach ($b in $blocks) {
    $idx++
    $summary = Summarize-Code $b.Code
    $range = if ($b.StartLine -eq $b.EndLine) { "L$($b.StartLine)" } else { "L$($b.StartLine)-L$($b.EndLine)" }
    $color = switch ($b.Tag) {
        "DROP" { "Red" }
        "SLOW" { "Yellow" }
        default { "Green" }
    }
    Write-Host ("  [{0}] {1,-4} ({2,-24}) {3,-8} {4}" -f $idx, $b.Tag, $b.Reason, $range, $summary) -ForegroundColor $color
}
Write-Host ""

if ($req -in @("preview", "--preview", "--dry-run", "dry-run", "list")) {
    Write-Host "Dry-run only (no files modified). Run 'termkit clean' to apply."
    return
}

$keepFlags = @()
foreach ($b in $blocks) { $keepFlags += $b.Rec }

if ($req -in @("all", "--all", "-all")) {
    for ($i = 0; $i -lt $keepFlags.Count; $i++) { $keepFlags[$i] = $false }
}
elseif ($req -in @("auto", "--auto", "-auto", "yes", "--yes", "-y")) {
    # Use recommended defaults
}
else {
    $recKeepIdx = @()
    $recDropIdx = @()
    for ($i = 0; $i -lt $blocks.Count; $i++) {
        if ($blocks[$i].Rec) { $recKeepIdx += ($i + 1) } else { $recDropIdx += ($i + 1) }
    }
    $keepStr = if ($recKeepIdx.Count -gt 0) { $recKeepIdx -join "," } else { "none" }
    $dropStr = if ($recDropIdx.Count -gt 0) { $recDropIdx -join "," } else { "none" }

    Write-Host "Choose action:"
    Write-Host "  [Enter / a] Apply recommended (keep: $keepStr | drop: $dropStr)"
    Write-Host "  [p]         Pick blocks one by one (y/n)"
    Write-Host "  [c]         Clean all (keep TermKit block only)"
    Write-Host "  [q]         Cancel (no changes)"
    $ans = (Read-Host "Selection [a]").Trim().ToLowerInvariant()

    if ($ans -in @("q", "quit", "n", "no")) {
        Write-Host "Cancelled (no changes made)."
        return
    }
    elseif ($ans -in @("c", "clean", "all")) {
        for ($i = 0; $i -lt $keepFlags.Count; $i++) { $keepFlags[$i] = $false }
    }
    elseif ($ans -in @("p", "pick")) {
        for ($i = 0; $i -lt $blocks.Count; $i++) {
            $b = $blocks[$i]
            $def = if ($b.Rec) { "Y" } else { "N" }
            $promptHint = if ($b.Rec) { "[Y/n]" } else { "[y/N]" }
            Write-Host ""
            Write-Host ("--- Block [{0}] {1} ({2}) L{3}-L{4} ---" -f ($i + 1), $b.Tag, $b.Reason, $b.StartLine, $b.EndLine)
            Write-Host $b.Code
            $pAns = (Read-Host "Keep block [$($i + 1)]? $promptHint").Trim().ToLowerInvariant()
            if ($pAns -eq "y" -or $pAns -eq "yes") { $keepFlags[$i] = $true }
            elseif ($pAns -eq "n" -or $pAns -eq "no") { $keepFlags[$i] = $false }
            else { $keepFlags[$i] = ($def -eq "Y") }
        }
    }
    elseif ($ans -notin @("", "a", "apply", "y", "yes")) {
        Write-Host "Unknown choice '$ans'; cancelled."
        return
    }
}

# Assemble new profile content
$outParts = New-Object System.Collections.Generic.List[string]
$keptCount = 0
$droppedCount = 0
for ($i = 0; $i -lt $blocks.Count; $i++) {
    if ($keepFlags[$i]) {
        $outParts.Add($blocks[$i].Code.TrimEnd())
        $keptCount++
    }
    else {
        $droppedCount++
    }
}
$outParts.Add($tkBlockText)
$newContent = ($outParts -join "`r`n`r`n") + "`r`n"

# Mandatory syntax pre-check using official PowerShell parser before touching disk!
$checkTokens = $null
$checkErrors = $null
[void][System.Management.Automation.Language.Parser]::ParseInput($newContent, [ref]$checkTokens, [ref]$checkErrors)
if ($checkErrors -and $checkErrors.Count -gt 0) {
    Write-Error "Aborting: generated profile failed PowerShell syntax check ($($checkErrors[0].Message)). Original file untouched."
    return
}

# Backup original & write clean profile (prune old clean backups to max 2)
$stamp = Get-Date -Format "yyyyMMdd-HHmmss"
$bakPath = "$target.bak-clean-$stamp"
Copy-Item -LiteralPath $target -Destination $bakPath -Force
$tDir = Split-Path -Parent $target
$tLeaf = Split-Path -Leaf $target
$oldCleans = @(Get-ChildItem -LiteralPath $tDir -Filter "$tLeaf.bak-clean-20*" -File -ErrorAction SilentlyContinue | Sort-Object Name -Descending)
if ($oldCleans.Count -gt 2) {
    $oldCleans | Select-Object -Skip 2 | Remove-Item -Force -ErrorAction SilentlyContinue
}
[void][IO.Directory]::CreateDirectory($tkDir)
[IO.File]::WriteAllText($lastCleanFile, "$target|$bakPath`r`n", [Text.UTF8Encoding]::new($false))
[IO.File]::WriteAllText($target, $newContent, $origEnc)

# Rebuild precompiled cache
$builder = [IO.Path]::Combine($tkDir, "build-cache.ps1")
if ([IO.File]::Exists($builder)) { try { & $builder } catch {} }

Write-Host ""
Write-Host "Cleaned profile: $target (kept $keptCount, dropped $droppedCount)"
Write-Host "  Backup  : $bakPath"
Write-Host "  Restore : termkit clean restore"
Write-Host "  Next    : Reopen PowerShell and run 'termkit bench' to verify speedup."
