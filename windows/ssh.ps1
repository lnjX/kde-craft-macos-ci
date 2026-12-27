# SPDX-FileCopyrightText: 2026 Linus Jahn <lnj@kaidan.im>
# SPDX-License-Identifier: CC0-1.0
#
# Opens an upterm SSH session (shell, exec, SFTP and port forwarding) that only accepts the
# workflow actor's GitHub SSH keys, posts the connection command on issue <issue> and waits until
# C:\continue exists, upterm ends or <minutes> have passed.
param([int]$Issue, [int]$Minutes = 60)
$ErrorActionPreference = 'Stop'
$dir = 'C:\upterm'
New-Item -ItemType Directory -Force $dir, "$HOME\.ssh" | Out-Null
gh release download -R owenthereal/upterm -p upterm_windows_amd64.tar.gz -D $dir --clobber
tar -xzf "$dir\upterm_windows_amd64.tar.gz" -C $dir
if (!(Test-Path "$HOME\.ssh\id_ed25519")) { ssh-keygen -q -t ed25519 -N '""' -f "$HOME\.ssh\id_ed25519" }
cmd /c "ssh-keyscan uptermd.upterm.dev >> `"$HOME\.ssh\known_hosts`" 2>nul"

# upterm needs a console of its own; the session runs on the interactive desktop
$p = Start-Process "$dir\upterm.exe" -PassThru -WindowStyle Minimized -ArgumentList @(
    'host', '--accept', '--full-access', '--github-user', $env:GITHUB_ACTOR,
    '--server', 'ssh://uptermd.upterm.dev:22', '--', 'pwsh', '-NoLogo')
$conn = $null
foreach ($i in 1..30) {
    Start-Sleep 2
    $out = (& "$dir\upterm.exe" session current 2>&1 | Out-String)
    if ($out -match 'ssh \S+@uptermd\.upterm\.dev') { $conn = $Matches[0]; break }
}
if (!$conn) {
    Write-Host $out
    & "$dir\upterm.exe" session list
    throw 'no upterm session'
}
gh issue comment $Issue --repo $env:GITHUB_REPOSITORY --body "run $env:GITHUB_RUN_ID job $env:GITHUB_JOB ($env:RUNNER_OS $env:RUNNER_ARCH): ``$conn``"
Write-Host "connect: $conn (keys of $env:GITHUB_ACTOR only)"
$end = (Get-Date).AddMinutes($Minutes)
while (!(Test-Path C:\continue) -and !$p.HasExited -and (Get-Date) -lt $end) { Start-Sleep 10 }
if (!$p.HasExited) { $p.Kill() }
