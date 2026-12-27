# SPDX-FileCopyrightText: 2026 Linus Jahn <lnj@kaidan.im>
# SPDX-License-Identifier: CC0-1.0
#
# GUI test environment: Prosody and a bot in WSL 1 (shares localhost with Windows), test CA in the
# Windows root store, test files and Python tools to control the desktop.
$ErrorActionPreference = 'Stop'
$repo = $env:GITHUB_WORKSPACE
$wslRepo = '/mnt/' + $repo.Substring(0, 1).ToLower() + ($repo.Substring(2) -replace '\\', '/')

$files = "$HOME\Documents\Test files äöü"
New-Item -ItemType Directory -Force $files, "$repo\work-img" | Out-Null
Add-Type -AssemblyName System.Drawing
foreach ($spec in @(@('photo', 1600, 1200, 'SteelBlue'), @('hochkant ß', 600, 1000, 'DarkOrange'))) {
    $bmp = New-Object System.Drawing.Bitmap $spec[1], $spec[2]
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.Clear([System.Drawing.Color]::FromName($spec[3]))
    $g.DrawString($spec[0], (New-Object System.Drawing.Font 'Segoe UI', 72), [System.Drawing.Brushes]::White, 40, 40)
    $bmp.Save("$files\$($spec[0]).jpg", [System.Drawing.Imaging.ImageFormat]::Jpeg)
}
Copy-Item "$files\photo.jpg" "$repo\work-img\"
Set-Content "$files\notes.txt" 'Hello from a text file'
$bytes = New-Object byte[] (3MB); (New-Object Random).NextBytes($bytes); [IO.File]::WriteAllBytes("$files\big.bin", $bytes)

Add-Content C:\Windows\System32\drivers\etc\hosts "`r`n127.0.0.1 xmpp.test conference.xmpp.test upload.xmpp.test"
wsl -u root bash -c "tr -d '\r' < '$wslRepo/windows/server.sh' > /root/server.sh; bash -x /root/server.sh setup '$wslRepo'"
if ($LASTEXITCODE -ne 0) { throw 'server setup failed' }
wsl -u root cat /root/gui/ca/ca.crt | Set-Content C:\ca.crt
Import-Certificate C:\ca.crt -CertStoreLocation Cert:\LocalMachine\Root | Out-Null
Start-Process wsl -WindowStyle Hidden -ArgumentList '-u', 'root', 'bash', '/root/server.sh', 'run'

pip install -q pyautogui pywinauto pillow mss
Copy-Item "$repo\windows\ui.py" C:\ui.py
Start-Sleep 10
wsl -u root bash -c 'tail -n 20 /root/gui/log/*'
Test-NetConnection xmpp.test -Port 5222 | Format-List
