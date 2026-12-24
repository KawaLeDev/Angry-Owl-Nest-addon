# Runs the real app on Windows with a stand-in game folder: the CI's last check, nothing here is for players.
$ErrorActionPreference = "Stop"
Set-Location $PSScriptRoot
$game = "C:\World of Warcraft\_forever_"
$toc = "$game\Interface\AddOns\AngryOwlNest"
New-Item -ItemType Directory -Force $toc | Out-Null
Copy-Item ..\AngryOwlNest\AngryOwlNest.toc $toc
$app = Start-Process .\AngryOwlNestApp.exe -PassThru
$file = "$env:APPDATA\AngryOwlNestApp\running"
foreach ($i in 1..40) { if (Test-Path $file) { break }; Start-Sleep -Milliseconds 500 }
$url = Get-Content $file
$s = Invoke-RestMethod "${url}status"
$s | Format-List
if ($s.game -ne $game) { throw "game folder not found by itself: $($s.game)" }
if (-not $s.addon) { throw "add-on not seen" }

# Start with Windows: on, then off, without a code.
$run = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Run"
function Save($auto) { Invoke-RestMethod -Method Post "${url}save" -Body (@{ game = $game; code = ""; autostart = $auto } | ConvertTo-Json) | Out-Null }
Save $true
$cmd = (Get-ItemProperty $run).AngryOwlNestApp
if ($cmd -notlike '"*AngryOwlNestApp.exe" --quiet') { throw "start with Windows: $cmd" }
Save $false
if ((Get-ItemProperty $run).AngryOwlNestApp) { throw "still starts with Windows" }

# A second start only shows the first one's window.
$second = Start-Process .\AngryOwlNestApp.exe -PassThru
if (-not $second.WaitForExit(10000)) { throw "two apps at once" }

$edge = "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe"
Start-Process $edge -Wait -ArgumentList "--headless=new", "--disable-gpu", "--window-size=560,820", "--virtual-time-budget=4000", "--user-data-dir=$env:TEMP\edge", "--screenshot=$PSScriptRoot\window.png", $url
if (-not (Test-Path window.png)) { throw "no picture of the window" }

Invoke-RestMethod -Method Post "${url}quit" | Out-Null
if (-not $app.WaitForExit(10000)) { throw "Quit does not quit" }
if (Test-Path $file) { throw "left its 'running' file behind" }
"The app starts, finds the game, saves, and quits."
