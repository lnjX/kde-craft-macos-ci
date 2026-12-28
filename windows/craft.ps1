# SPDX-FileCopyrightText: 2026 Linus Jahn <lnj@kaidan.im>
# SPDX-License-Identifier: CC0-1.0
#
# Mirrors KDE's .craft_windows_base GitLab template (sysadmin/craft-ci) without signing.
# usage: craft.ps1 setup <project> <git-url> <ref> <platform> [blueprint patch]
#        craft.ps1 <craft args...>    (after setup, runs CraftMaster -c <args>)
# No param block: PowerShell would try to bind Craft's options.
$ErrorActionPreference = 'Stop'
$env:PYTHONUTF8 = '1'
$W = 'C:\Craft'

function Invoke-CraftMaster {
    python "$W\craftmaster\CraftMaster.py" --config "$W\CraftConfig.ini" `
        --config-override "$W\src\.craft.ini" --target (Get-Content "$W\platform") @args
    # throw instead of exit to stop steps calling this script several times
    if ($LASTEXITCODE -ne 0) { throw "Craft failed with exit code $LASTEXITCODE" }
}

if ($args[0] -eq 'setup') {
    $null, $project, $url, $ref, $platform, $patch = $args
    git config --global core.autocrlf false
    git config --global core.longpaths true
    New-Item -ItemType Directory -Force $W | Out-Null
    Set-Location $W
    Set-Content platform $platform
    git clone -q https://invent.kde.org/packaging/craftmaster.git --branch=master
    git clone -q https://invent.kde.org/sysadmin/craft-ci.git --depth=1
    git clone -q $url src
    git -C src checkout -q $ref
    if ($LASTEXITCODE -ne 0) { exit 1 }
    git -C src log -1 --oneline
    if (!(Test-Path src\.craft.ini)) { New-Item src\.craft.ini | Out-Null }

    # KDE's CI config, but without code signing and with the runner's Python and MSYS2
    $python = (Split-Path (Get-Command python).Source) -replace '\\', '/'
    $config = Get-Content craft-ci\qt6\CraftConfig.ini -Raw
    $config = $config -replace '(?m)^Msys\s*=.*$', 'Msys = C:/msys64'
    $config = $config -replace '(?m)^Paths/Python\s*=\s*C:.*$', "Paths/Python = $python/"
    $config = $config -replace '(?m)^Paths/Python27\s*=.*$', ''
    $config = $config -replace '(?m)^CodeSigning/Enabled\s*=.*$', 'CodeSigning/Enabled = False'
    $config = $config -replace '(?m)^CodeSigning/WindowsCustomSignCommand\s*=.*$', ''
    $config = $config -replace '(?m)^ContinuousIntegration/UpdateRepository\s*=.*$', 'ContinuousIntegration/UpdateRepository = False'
    $config = $config -replace '(?m)^Paths/DownloadDir\s*=\s*Z:.*$', 'Paths/DownloadDir = C:/craft-downloads/'
    # packages built here are kept between runs, see cache.py
    $config = $config -replace '(?m)^Packager/CacheDir\s*=.*$', "Packager/CacheDir = C:/craft-binary`nPackager/PackageSrc = False"
    Set-Content CraftConfig.ini $config

    Invoke-CraftMaster --setup
    Invoke-CraftMaster -c -i --options virtual.ignored=True --update craft
    $bp = Get-ChildItem "$W\blueprints", "$W\$platform\etc\blueprints" -Directory -Recurse -Depth 2 -Filter craft-blueprints-kde -ErrorAction SilentlyContinue |
        Select-Object -First 1
    # kaidan-windows.patch only changes the package and KNotifications (own patch level), so it is not part of the cache key
    foreach ($name in @($patch, 'kaidan-windows.patch') | Where-Object { $_ }) {
        Write-Host "applying patches/$name in $($bp.FullName)"
        git -C $bp.FullName apply -v "$env:GITHUB_WORKSPACE\patches\$name"
        if ($LASTEXITCODE -ne 0) { exit 1 }
    }
    exit 0
}

Push-Location $W
try { Invoke-CraftMaster -c @args } finally { Pop-Location }
