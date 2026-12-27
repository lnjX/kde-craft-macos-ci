# SPDX-FileCopyrightText: 2026 Linus Jahn <lnj@kaidan.im>
# SPDX-License-Identifier: CC0-1.0
#
# Starts the installed app, takes a screenshot after <seconds> and fails if it exited before.
param([string]$Exe, [string]$Out, [int]$Seconds = 30)
New-Item -ItemType Directory -Force $Out | Out-Null
$env:QT_LOGGING_TO_CONSOLE = '1'
$env:QT_FORCE_STDERR_LOGGING = '1'
$p = Start-Process $Exe -PassThru -RedirectStandardError "$Out\stderr.log" -RedirectStandardOutput "$Out\stdout.log"
$null = $p.Handle   # needed for ExitCode
$exited = $p.WaitForExit($Seconds * 1000)
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
$b = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
$bmp = New-Object System.Drawing.Bitmap $b.Width, $b.Height
[System.Drawing.Graphics]::FromImage($bmp).CopyFromScreen($b.Location, [System.Drawing.Point]::Empty, $b.Size)
$bmp.Save("$Out\screen.png")
Get-Content "$Out\stderr.log", "$Out\stdout.log"
if ($exited) {
    Write-Host ('app exited with 0x{0:X8}' -f $p.ExitCode)
    Get-WinEvent -FilterHashtable @{LogName = 'Application'; Id = 1000, 1001 } -MaxEvents 4 -ErrorAction SilentlyContinue | Format-List TimeCreated, Message
    exit 1
}
$p.Kill()
