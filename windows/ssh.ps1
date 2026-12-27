# SPDX-FileCopyrightText: 2026 Linus Jahn <lnj@kaidan.im>
# SPDX-License-Identifier: CC0-1.0
#
# Opens an upterm SSH session (shell, exec, SFTP and port forwarding) that only accepts the
# workflow actor's GitHub SSH keys, posts the connection command on issue <issue> and waits until
# C:\continue exists, the session ends or <minutes> have passed.
param([int]$Issue, [int]$Minutes = 60)
$ErrorActionPreference = 'Stop'
$dir = 'C:\upterm'
New-Item -ItemType Directory -Force $dir, "$HOME\.ssh" | Out-Null
gh release download -R owenthereal/upterm -p upterm_windows_amd64.tar.gz -D $dir --clobber
tar -xzf "$dir\upterm_windows_amd64.tar.gz" -C $dir
if (!(Test-Path "$HOME\.ssh\id_ed25519")) { ssh-keygen -q -t ed25519 -N '""' -f "$HOME\.ssh\id_ed25519" }
# the relay's key as published in upterm's README
Set-Content "$dir\known_hosts" '@cert-authority uptermd.upterm.dev ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAICiecex8Dq718eSe1CCLgLvDmI7AagvCtax7brPFWkh4'

# The session runs in a background process on the interactive desktop.
# No stderr redirection to a pipe: the background process would keep it open.
cmd /c "$dir\upterm.exe host --detach --accept --full-access --output json --known-hosts $dir\known_hosts --authorized-user github:$env:GITHUB_ACTOR --server ssh://uptermd.upterm.dev:22 -- pwsh -NoLogo > $dir\session.json 2> $dir\error.log"
$code = $LASTEXITCODE
Get-Content "$dir\error.log"
if ($code -ne 0) { throw "upterm failed with $code" }
$session = Get-Content "$dir\session.json" -Raw | ConvertFrom-Json
gh issue comment $Issue --repo $env:GITHUB_REPOSITORY --body "run $env:GITHUB_RUN_ID job $env:GITHUB_JOB ($env:RUNNER_OS $env:RUNNER_ARCH): ``$($session.sshCommand)``"
Write-Host "connect: $($session.sshCommand) (keys of $env:GITHUB_ACTOR only)"
$end = (Get-Date).AddMinutes($Minutes)
while (!(Test-Path C:\continue) -and (Get-Date) -lt $end) {
    Start-Sleep 10
    & "$dir\upterm.exe" session info $session.name *> $null
    if ($LASTEXITCODE -eq 4) { break }
}
& "$dir\upterm.exe" session stop $session.name
exit 0
