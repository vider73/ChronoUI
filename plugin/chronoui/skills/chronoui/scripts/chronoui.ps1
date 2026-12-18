<#
chronoui.ps1 - the chronoui plug-in's commands on Windows.

  chronoui.ps1 doctor                           the C++ toolchain, CMake, Ninja and the ChronoUI package here
  chronoui.ps1 sdk [-Force]                     install (or refresh) the ChronoUI package for this PC
  chronoui.ps1 new <Name> <Folder>              a new app from the template
  chronoui.ps1 build [<Folder>] [-Preset <p>]   configure + build + test; prints the exe
  chronoui.ps1 shot <exe> <png> [-ExeArgs "<args>"] [-StepsJson '<json>'] [-Wait 3]
                                                a PNG of the app's own window (never the screen)

  -Toolchain msvc|gcc   which compiler when both are installed (default: msvc, i.e. Visual Studio 2022)

Runs on Windows PowerShell 5.1 and on PowerShell 7:
  powershell -NoProfile -ExecutionPolicy Bypass -File <this file> <command> ...
The last line of every command is "CHRONOUI <COMMAND> OK: ..." or "CHRONOUI <COMMAND> FAILED: <why>"
(exit code 0 / 1). The package goes to CHRONOUI_PREFIX if set, else %LOCALAPPDATA%\ChronoUI\sdk.
#>
param(
    [Parameter(Position = 0)][string]$Command,
    [Parameter(Position = 1)][string]$Arg1,
    [Parameter(Position = 2)][string]$Arg2,
    [string]$Preset,
    [ValidateSet('', 'msvc', 'gcc')][string]$Toolchain = '',
    [string]$ExeArgs,
    [string]$StepsJson,
    [int]$Wait = 3,
    [switch]$Force
)
$ErrorActionPreference = 'Stop'
$Here = $PSScriptRoot
$SkillDir = Split-Path -Parent $Here
$SdkSrc = Join-Path $SkillDir 'sdk'
$Template = Join-Path $SkillDir 'template'
$Prefix = if ($env:CHRONOUI_PREFIX) { $env:CHRONOUI_PREFIX } else { Join-Path $env:LOCALAPPDATA 'ChronoUI\sdk' }
$StampName = 'chronoui-plugin.version'
$ManifestName = 'chronoui-plugin.files'   # what the last install wrote: a refresh removes exactly that

# Write-Host, not Write-Output: functions here return values, and output would join them.
function Say([string]$text) { Write-Host $text }
function Finish([string]$cmd, [bool]$ok, [string]$text) {
    Say ("CHRONOUI {0} {1}: {2}" -f $cmd.ToUpperInvariant(), $(if ($ok) { 'OK' } else { 'FAILED' }), $text)
    exit $(if ($ok) { 0 } else { 1 })
}

# Runs a native program, its stdout and stderr into $Log (or returned), and gives back the exit code.
# (ErrorActionPreference Stop would turn the first stderr line into an exception on PowerShell 5.1.)
function Invoke-Native([string]$Exe, [string[]]$ArgList, [string]$Log) {
    $old = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
    try {
        $out = & $Exe @ArgList 2>&1 | ForEach-Object { "$_" }
        $code = $LASTEXITCODE
    } finally { $ErrorActionPreference = $old }
    if ($null -eq $out) { $out = @() }
    if ($Log) { [IO.File]::WriteAllLines($Log, [string[]]@($out)) } else { $script:LastOutput = @($out) }
    return $code
}

# --- what is installed -------------------------------------------------------------------------------
function Find-Exe([string]$Name, [string[]]$Dirs) {
    $c = Get-Command $Name -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($c) { return $c.Source }
    foreach ($d in $Dirs) {
        foreach ($p in @(Get-Item -Path (Join-Path $d "$Name.exe") -ErrorAction SilentlyContinue)) { return $p.FullName }
    }
    return $null
}

# Where GCC lands when it is installed but not on PATH: scoop, winget, MSYS2, a plain mingw64.
$GccDirs = @(
    (Join-Path $env:USERPROFILE 'scoop\apps\mingw-winlibs\current\bin'),
    (Join-Path $env:USERPROFILE 'scoop\apps\mingw\current\bin'),
    (Join-Path $env:LOCALAPPDATA 'Microsoft\WinGet\Packages\BrechtSanders.WinLibs.*\mingw64\bin'),
    'C:\msys64\ucrt64\bin', 'C:\msys64\mingw64\bin', 'C:\mingw64\bin'
)
$ToolDirs = @((Join-Path $env:USERPROFILE 'scoop\shims'), (Join-Path $env:LOCALAPPDATA 'Microsoft\WinGet\Links'))

function Get-Msvc {
    $vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'
    if (-not (Test-Path -LiteralPath $vswhere)) { return $null }
    $q = @('-version', '[17.0,18.0)', '-products', '*', '-latest', '-requires', 'Microsoft.VisualStudio.Component.VC.Tools.x86.x64', '-property')
    $null = Invoke-Native $vswhere ($q + 'installationPath') $null
    $path = $script:LastOutput | Where-Object { $_ -and (Test-Path -LiteralPath $_) } | Select-Object -First 1
    if (-not $path) { return $null }
    $null = Invoke-Native $vswhere ($q + 'catalog_productDisplayVersion') $null
    return [pscustomobject]@{ Path = $path; Version = ($script:LastOutput | Select-Object -First 1) }
}

function Get-Tools {
    $t = [ordered]@{}
    $t.cmake = Find-Exe 'cmake' $ToolDirs
    $t.msvc = Get-Msvc
    if (-not $t.cmake -and $t.msvc) {   # Visual Studio brings its own CMake
        $vsCmake = Join-Path $t.msvc.Path 'Common7\IDE\CommonExtensions\Microsoft\CMake\CMake\bin\cmake.exe'
        if (Test-Path -LiteralPath $vsCmake) { $t.cmake = $vsCmake }
    }
    $t.gpp = Find-Exe 'g++' $GccDirs
    $t.ninja = Find-Exe 'ninja' ($ToolDirs + $GccDirs)
    return [pscustomobject]$t
}

function Get-CMakeVersion([string]$cmake) {
    if (-not $cmake) { return $null }
    $null = Invoke-Native $cmake @('--version') $null
    if (("$script:LastOutput") -match 'cmake version (\d+)\.(\d+)\.?(\d*)') { return [version]("{0}.{1}" -f $Matches[1], $Matches[2]) }
    return $null
}

# The toolchain a build uses: -Toolchain, else what -Preset implies, else Visual Studio, else GCC.
function Select-Toolchain($tools, [string]$preset) {
    $want = $Toolchain
    if (-not $want -and $preset) { $want = $(if ($preset -like '*gcc*') { 'gcc' } else { 'msvc' }) }
    $haveGcc = $tools.gpp -and $tools.ninja
    if ($want -eq 'msvc' -and -not $tools.msvc) { return $null }
    if ($want -eq 'gcc' -and -not $haveGcc) { return $null }
    if ($want) { $tc = $want } elseif ($tools.msvc) { $tc = 'msvc' } elseif ($haveGcc) { $tc = 'gcc' } else { return $null }
    if ($tc -eq 'gcc') {   # put g++ and ninja on this process's PATH (CMake and the presets look there)
        $env:PATH = (Split-Path -Parent $tools.gpp) + ';' + (Split-Path -Parent $tools.ninja) + ';' + $env:PATH
    }
    if ($tools.cmake) { $env:PATH = (Split-Path -Parent $tools.cmake) + ';' + $env:PATH }
    return $tc
}

function Get-PackageState {
    $cfg = Join-Path $Prefix 'lib\cmake\ChronoUI\ChronoUIConfig.cmake'
    $stamp = Join-Path $Prefix $StampName
    $want = (Get-Content -LiteralPath (Join-Path $SdkSrc 'VERSION') -ErrorAction SilentlyContinue | Select-Object -First 1)
    if (-not (Test-Path -LiteralPath $cfg)) { return [pscustomobject]@{ State = 'missing'; Have = $null; Want = $want } }
    if (-not (Test-Path -LiteralPath $stamp)) { return [pscustomobject]@{ State = 'external'; Have = $null; Want = $want } }
    $have = Get-Content -LiteralPath $stamp | Select-Object -First 1
    return [pscustomobject]@{ State = $(if ($have -eq $want) { 'ok' } else { 'stale' }); Have = $have; Want = $want }
}

function Show-InstallHelp {
    Say 'No C++ toolchain found. Either of these works (ask the user before installing anything):'
    Say '  - Visual Studio 2022 (Community is free) with the "Desktop development with C++" workload'
    if (Get-Command scoop -ErrorAction SilentlyContinue) {
        Say '  - GCC + Ninja + CMake, no admin rights:  scoop install mingw-winlibs ninja cmake'
    } else {
        Say '  - GCC + Ninja + CMake:  winget install BrechtSanders.WinLibs.POSIX.UCRT Ninja-build.Ninja Kitware.CMake'
    }
    Say 'Then open a new terminal (PATH) and run doctor again.'
}

# --- the ChronoUI package ----------------------------------------------------------------------------
# Installs $SdkSrc (the ChronoUI tree the plug-in carries) as a CMake package into $Prefix. Leaves alone
# a package the plug-in did not install (no stamp) unless -Force.
function Install-Package($tools, [string]$tc, [bool]$force) {
    $st = Get-PackageState
    if ($st.State -eq 'ok' -and -not $force) { Say "package   ok ($($st.Have)) in $Prefix"; return $true }
    if ($st.State -eq 'external' -and -not $force) {
        Say "package   $Prefix holds a ChronoUI package the plug-in did not install: used as it is (-Force replaces it)"
        return $true
    }
    if (-not (Test-Path -LiteralPath (Join-Path $SdkSrc 'CMakeLists.txt'))) {
        Say "The plug-in has no sdk/ folder ($SdkSrc): it was not assembled (tools/build_plugin.py)."; return $false
    }
    $build = Join-Path ([IO.Path]::GetTempPath()) ("chronoui-sdk-" + [guid]::NewGuid().ToString('N').Substring(0, 8))
    $log = Join-Path ([IO.Path]::GetTempPath()) 'chronoui-sdk-install.log'
    $gen = if ($tc -eq 'gcc') { @('-G', 'Ninja', '-DCMAKE_CXX_COMPILER=g++') } else { @('-G', 'Visual Studio 17 2022', '-A', 'x64') }
    Say "package   installing ChronoUI $($st.Want) into $Prefix ($tc) ..."
    try {
        $code = Invoke-Native $tools.cmake (@('-S', $SdkSrc, '-B', $build) + $gen + @(
            '-DCHRONOUI_BUILD_EXAMPLES=OFF', '-DCHRONOUI_LEGACY=OFF', '-DCHRONOUI_INSTALL=ON')) $log
        if ($code -ne 0) { Get-Content $log | Select-Object -Last 15 | ForEach-Object { Say "  $_" }; return $false }
        # A refresh removes the files the previous install listed (no stale headers left behind),
        # and only those: CHRONOUI_PREFIX may be a folder shared with other libraries.
        $manifest = Join-Path $Prefix $ManifestName
        if (Test-Path -LiteralPath $manifest) {
            $root = [IO.Path]::GetFullPath($Prefix).TrimEnd('\') + '\'
            foreach ($f in Get-Content -LiteralPath $manifest) {
                if (-not $f.Trim()) { continue }
                try { $full = [IO.Path]::GetFullPath($f.Trim()) } catch { continue }   # a line that is no path: skip it
                if ($full.StartsWith($root, [StringComparison]::OrdinalIgnoreCase)) { Remove-Item -LiteralPath $full -Force -ErrorAction SilentlyContinue }
            }
        }
        $code = Invoke-Native $tools.cmake @('--install', $build, '--prefix', $Prefix, '--config', 'Release') $log
        if ($code -ne 0) { Get-Content $log | Select-Object -Last 15 | ForEach-Object { Say "  $_" }; return $false }
        $im = Join-Path $build 'install_manifest.txt'
        if (Test-Path -LiteralPath $im) { Copy-Item -LiteralPath $im -Destination $manifest -Force }
        [IO.File]::WriteAllText((Join-Path $Prefix $StampName), "$($st.Want)`n")
        Say "package   ok ($($st.Want)) in $Prefix"
        return $true
    } finally {
        Remove-Item -LiteralPath $build -Recurse -Force -ErrorAction SilentlyContinue
    }
}

# --- commands ----------------------------------------------------------------------------------------
function Invoke-Doctor {
    $tools = Get-Tools
    $cv = Get-CMakeVersion $tools.cmake
    Say ("cmake     {0}" -f $(if ($tools.cmake) { "$cv  $($tools.cmake)" } else { 'not found' }))
    Say ("msvc      {0}" -f $(if ($tools.msvc) { "Visual Studio 2022 $($tools.msvc.Version)  $($tools.msvc.Path)" } else { 'not found (Visual Studio 2022 with C++)' }))
    if ($tools.gpp) {
        $null = Invoke-Native $tools.gpp @('-dumpfullversion') $null; $gv = "$script:LastOutput".Trim()
        $null = Invoke-Native $tools.gpp @('-dumpmachine') $null; $gm = "$script:LastOutput".Trim()
        Say "gcc       $gv ($gm)  $($tools.gpp)"
    } else { Say 'gcc       not found' }
    Say ("ninja     {0}" -f $(if ($tools.ninja) { $tools.ninja } else { 'not found' }))
    $st = Get-PackageState
    $desc = switch ($st.State) {
        'ok' { "ok ($($st.Have))" } 'stale' { "older ($($st.Have)); 'sdk' refreshes it to $($st.Want)" }
        'missing' { "not installed yet; 'sdk' (or the first 'build') installs it" }
        'external' { 'installed by something else; used as it is' }
    }
    Say "package   $desc  $Prefix"
    $tcs = @(); if ($tools.msvc) { $tcs += 'msvc' }; if ($tools.gpp -and $tools.ninja) { $tcs += 'gcc' }
    if (-not $tools.cmake) { Show-InstallHelp; Finish 'doctor' $false 'no CMake' }
    if ($cv -and $cv -lt [version]'3.25') { Finish 'doctor' $false "CMake $cv is too old (3.25 or newer)" }
    if (-not $tcs) { Show-InstallHelp; Finish 'doctor' $false 'no C++ toolchain' }
    Finish 'doctor' $true ("toolchain {0}, package {1}" -f ($tcs -join ' + '), $st.State)
}

function Invoke-Sdk {
    $tools = Get-Tools
    $tc = Select-Toolchain $tools $Preset
    if (-not $tc -or -not $tools.cmake) { Show-InstallHelp; Finish 'sdk' $false 'no C++ toolchain or no CMake' }
    if (Install-Package $tools $tc $Force.IsPresent) { Finish 'sdk' $true $Prefix } else { Finish 'sdk' $false "could not install into $Prefix" }
}

function Invoke-New([string]$Name, [string]$Folder) {
    if ($Name -notmatch '^[A-Za-z][A-Za-z0-9_]{0,63}$') { Finish 'new' $false "bad name '$Name': a letter, then letters, digits or _" }
    if (-not $Folder) { Finish 'new' $false 'missing <Folder> (the new project''s own folder)' }
    $dest = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Folder)
    if ((Test-Path -LiteralPath $dest) -and (Get-ChildItem -LiteralPath $dest -Force | Select-Object -First 1)) {
        Finish 'new' $false "folder not empty: $dest"
    }
    $map = [ordered]@{ '__NAME_UPPER__' = $Name.ToUpperInvariant(); '__NAME_LOWER__' = $Name.ToLowerInvariant(); '__NAME__' = $Name }
    $utf8 = New-Object System.Text.UTF8Encoding($false)
    $n = 0
    foreach ($f in Get-ChildItem -LiteralPath $Template -Recurse -File -Force) {
        $rel = $f.FullName.Substring($Template.Length).TrimStart('\', '/')
        foreach ($k in $map.Keys) { $rel = $rel.Replace($k, $map[$k]) }
        $target = Join-Path $dest $rel
        New-Item -ItemType Directory -Force -Path (Split-Path -Parent $target) | Out-Null
        $bytes = [IO.File]::ReadAllBytes($f.FullName)
        $bom = $bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF
        $skip = $(if ($bom) { 3 } else { 0 })
        $text = $utf8.GetString($bytes, $skip, $bytes.Length - $skip)
        foreach ($k in $map.Keys) { $text = $text.Replace($k, $map[$k]) }
        $out = $utf8.GetBytes($text)
        if ($bom) { $out = [byte[]](0xEF, 0xBB, 0xBF) + $out }
        [IO.File]::WriteAllBytes($target, $out)
        $n++
    }
    Say "Created the ChronoUI app '$Name' in $dest ($n files)."
    $tools = Get-Tools
    $tc = Select-Toolchain $tools $Preset
    if ($tc -and $tools.cmake) { $null = Install-Package $tools $tc $false } else { Say "No C++ toolchain yet: run 'doctor'." }
    Say "Next: write src/main.cpp (the window) and src/core.cpp (the logic), then 'build `"$dest`"'."
    Finish 'new' $true $dest
}

function Invoke-Build([string]$Folder) {
    $proj = if ($Folder) { $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Folder) } else { (Get-Location).Path }
    $lists = Join-Path $proj 'CMakeLists.txt'
    if (-not (Test-Path -LiteralPath $lists)) { Finish 'build' $false "no CMakeLists.txt in $proj" }
    if (-not (Test-Path -LiteralPath (Join-Path $proj 'CMakePresets.json'))) { Finish 'build' $false "no CMakePresets.json in $proj" }
    $pm = Select-String -LiteralPath $lists -Pattern '^\s*project\(\s*([A-Za-z0-9_]+)' | Select-Object -First 1
    if (-not $pm) { Finish 'build' $false "no project(<name>) in $lists" }
    $name = $pm.Matches[0].Groups[1].Value
    $tools = Get-Tools
    $tc = Select-Toolchain $tools $Preset
    if (-not $tc -or -not $tools.cmake) {
        Show-InstallHelp
        Finish 'build' $false $(if ($Preset -or $Toolchain) { "the toolchain for '$Preset$Toolchain' is not installed" } else { 'no C++ toolchain or no CMake' })
    }
    $p = if ($Preset) { $Preset } elseif ($tc -eq 'gcc') { 'windows-gcc' } else { 'windows-release' }
    if (Select-String -LiteralPath $lists -Pattern 'find_package\(\s*ChronoUI' -Quiet) {
        if (-not (Install-Package $tools $tc $false)) { Finish 'build' $false 'the ChronoUI package could not be installed' }
    }
    $logDir = Join-Path $proj 'build'
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    $log = Join-Path $logDir "chronoui-$p.log"
    Say "build     $name, preset $p ($tc) ..."
    Push-Location -LiteralPath $proj
    try { $code = Invoke-Native $tools.cmake @('--workflow', '--preset', $p) $log } finally { Pop-Location }
    $lines = Get-Content -LiteralPath $log
    $warn = @($lines | Where-Object { $_ -match 'warning C\d+:|: warning:|\.rsrc merge failure|ld(\.exe)?: warning' } | Sort-Object -Unique)
    $tests = ($lines | Where-Object { $_ -match 'tests passed|tests failed' } | Select-Object -Last 1)
    if ($code -ne 0) {
        $lines | Where-Object { $_ -match '(?<![\w-])error\b|undefined reference|CMake Error|\*\*\*Failed|FAILED:' } |
            Select-Object -First 20 | ForEach-Object { Say "  $_" }
        if ($lines -match 'LNK1104|Permission denied') { Say "  The program is probably still running (its .exe is locked): close it and build again." }
        Finish 'build' $false "see $log"
    }
    $warn | Select-Object -First 10 | ForEach-Object { Say "  $_" }
    # The program of THIS preset: its build folder is the one CMake names while configuring (the newest
    # exe under build/ could be another preset's, when this one had nothing to rebuild).
    $bin = ($lines | Where-Object { $_ -match 'Build files have been written to: (.+)$' } | Select-Object -Last 1)
    $root = if ($bin -match 'Build files have been written to: (.+)$') { $Matches[1].Trim() } else { Join-Path $proj 'build' }
    $exe = Get-ChildItem -LiteralPath $root -Recurse -Filter "$name.exe" -ErrorAction SilentlyContinue |
        Sort-Object LastWriteTime -Descending | Select-Object -First 1
    $exePath = if ($exe) { $exe.FullName } else { '(no exe found)' }
    Finish 'build' $true ("{0} | {1} warnings | {2}" -f $exePath, $warn.Count, $(if ($tests) { $tests.Trim() } else { 'no tests' }))
}

function Invoke-Shot([string]$Exe, [string]$Png) {
    if (-not $Exe -or -not (Test-Path -LiteralPath $Exe)) { Finish 'shot' $false "no program at '$Exe'" }
    if (-not $Png) { Finish 'shot' $false 'missing <png>' }
    $Png = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Png)
    $shoot = Join-Path $Here 'shoot.ps1'
    $a = @{ Exe = (Resolve-Path -LiteralPath $Exe).Path; Out = $Png; Wait = $Wait }
    if ($ExeArgs) { $a.ExeArgs = $ExeArgs }
    if ($StepsJson) {   # [{"type":"Ada"},{"keys":"{ENTER}"},{"click":[120,80]}] -> the hashtables shoot.ps1 takes
        # Into a variable first: Windows PowerShell 5.1 emits a JSON array as ONE object, so
        # @(ConvertFrom-Json ...) would be a one-element array holding the whole list.
        try { $parsed = ConvertFrom-Json $StepsJson } catch { Finish 'shot' $false "bad -StepsJson: $($_.Exception.Message)" }
        $steps = @()
        $known = 'type', 'keys', 'wait', 'click', 'drag', 'hold', 'seconds', 'release', 'shot', 'close', 'record', 'fps', 'width', 'stop'
        foreach ($o in $parsed) {
            $h = @{}; foreach ($pr in $o.PSObject.Properties) { $h[$pr.Name] = $pr.Value }
            # get_Keys(), not .Keys: a step {"keys": ...} makes .Keys that entry's value
            $bad = @($h.get_Keys() | Where-Object { $known -notcontains $_ })
            if ($bad.Count -or -not $h.Count) { Finish 'shot' $false "unknown step $(ConvertTo-Json $o -Compress -Depth 3)" }
            $steps += $h
        }
        $a.Steps = $steps
    }
    if (Test-Path -LiteralPath $Png) { Remove-Item -LiteralPath $Png -Force }
    try { $out = & $shoot @a *>&1 | ForEach-Object { "$_" } }
    catch { Finish 'shot' $false $_.Exception.Message }   # e.g. a step refused: another window was in front
    $out | ForEach-Object { Say "  $_" }
    if (-not (Test-Path -LiteralPath $Png)) { Finish 'shot' $false 'no picture was written' }
    $size = ($out | Where-Object { $_ -match '\((\d+x\d+)\)' } | Select-Object -Last 1)
    Finish 'shot' $true ("{0} {1}" -f $Png, $(if ($size -match '\((\d+x\d+)\)') { "($($Matches[1]))" } else { '' }))
}

switch ($Command) {
    'doctor' { Invoke-Doctor }
    'sdk'    { Invoke-Sdk }
    'new'    { Invoke-New $Arg1 $Arg2 }
    'build'  { Invoke-Build $Arg1 }
    'shot'   { Invoke-Shot $Arg1 $Arg2 }
    default  {
        Say 'Usage: chronoui.ps1 doctor | sdk [-Force] | new <Name> <Folder> | build [<Folder>] [-Preset p] | shot <exe> <png>'
        exit $(if ($Command) { 1 } else { 0 })
    }
}
