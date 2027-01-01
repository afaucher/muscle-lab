# run.ps1 - play the muscle lab. Windows PowerShell 5.1 or pwsh.
#   .\run.ps1            the game. F1 inside it opens the test range
#   .\run.ps1 -Editor    open the project in the Godot editor
#   .\run.ps1 -Gpu       what the graphics card spends its time on, in a window, about a minute (..\launch\gpu.cmd)
#   .\run.ps1 -Threat    the threat test: a stand-in player against each enemy, without a window (..\launch\threat.cmd)
# The first run downloads Godot 4.7 into build\ (about 80 MB) and checks it. Nothing is installed.
# Set MUSCLELAB_GODOT to a Godot 4.7 .exe to use that one instead.
param([switch]$Editor, [switch]$Threat, [switch]$Gpu, [Parameter(ValueFromRemainingArguments = $true)][string[]]$GameArgs = @())
$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"
$here = $PSScriptRoot
$tag = "4.7-stable"
$sha = "02a5312236f4e0209c78bcb2f52135b1963e6b8888c873c9cee81459e60bcd71"
$engine = $env:MUSCLELAB_GODOT
if (-not $engine) {
    $dir = Join-Path $here "build\godot"
    $engine = Join-Path $dir "Godot_v${tag}_win64.exe"
    if (-not (Test-Path -LiteralPath $engine)) {
        New-Item -ItemType Directory -Force $dir | Out-Null
        Set-Content -LiteralPath (Join-Path $here "build\.gdignore") -Value ""
        $zip = Join-Path $dir "godot.zip"
        Write-Host "Downloading Godot $tag (about 80 MB, first run only)..." -ForegroundColor Cyan
        [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
        Invoke-WebRequest -UseBasicParsing "https://github.com/godotengine/godot-builds/releases/download/$tag/Godot_v${tag}_win64.exe.zip" -OutFile $zip
        if ((Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash -ne $sha) { Remove-Item -LiteralPath $zip; throw "The Godot download does not match its checksum. Run this again." }
        Expand-Archive -LiteralPath $zip -DestinationPath $dir -Force
        Remove-Item -LiteralPath $zip
    }
}
foreach ($dll in "MSVCP140.dll", "MSVCP140_ATOMIC_WAIT.dll", "VCRUNTIME140_1.dll") {
    if (-not (Test-Path -LiteralPath (Join-Path $env:SystemRoot "System32\$dll"))) { throw "Windows is missing $dll, which the physics needs. Install the Microsoft Visual C++ Redistributable (x64) and run this again." }
}
if ($Editor) { Start-Process -FilePath $engine -ArgumentList @("--path", "`"$here`"", "--editor"); return }
# an update that arrived while the game was open waits beside the file it replaces
Get-ChildItem -LiteralPath (Join-Path $here "bin") -Filter "*.new" -File | ForEach-Object { Move-Item -Force -LiteralPath $_.FullName -Destination ($_.FullName -replace "\.new$", "") }
$list = Join-Path $here ".godot\extension_list.cfg"
$newest = (Get-ChildItem -Recurse -File -LiteralPath (Join-Path $here "scripts"), (Join-Path $here "mind"), (Join-Path $here "bench"), (Join-Path $here "addons"), (Join-Path $here "bin") | Sort-Object LastWriteTime | Select-Object -Last 1).LastWriteTime
if (-not (Test-Path -LiteralPath $list) -or (Get-Item -LiteralPath $list).LastWriteTime -lt $newest) {
    Write-Host "Preparing the project..." -ForegroundColor Cyan
    Start-Process -FilePath $engine -ArgumentList @("--path", "`"$here`"", "--headless", "--import") -Wait
    if (Test-Path -LiteralPath $list) { (Get-Item -LiteralPath $list).LastWriteTime = Get-Date }
}
if ($Gpu) {
    $console = $engine -replace "\.exe$", "_console.exe"; if (-not (Test-Path -LiteralPath $console)) { $console = $engine }
    $log = Join-Path $here "..\coach\gpu.txt"; New-Item -ItemType Directory -Force (Split-Path $log) | Out-Null
    $ErrorActionPreference = "Continue"
    & $console --path $here res://bench/gpu_test.tscn -- gpu 2>$null | Where-Object { $_ -notmatch "^Godot|^Vulkan|^D3D|^learned|^\s*$" } | Tee-Object -FilePath $log
    return
}
if ($Threat) {
    $console = $engine -replace "\.exe$", "_console.exe"; if (-not (Test-Path -LiteralPath $console)) { $console = $engine }
    if (-not $GameArgs.Count) { $GameArgs = @("all", "8", "5") }
    $log = Join-Path $here "..\coach\threat.txt"; New-Item -ItemType Directory -Force (Split-Path $log) | Out-Null
    $ErrorActionPreference = "Continue"
    & $console --path $here --headless res://bench/trial.tscn -- trial @GameArgs 2>$null | Where-Object { $_ -notmatch "^Godot|^learned|^\s*$" } | Tee-Object -FilePath $log
    return
}
$a = @("--path", "`"$here`""); if ($GameArgs.Count) { $a += "--"; $a += $GameArgs }
Start-Process -FilePath $engine -ArgumentList $a
