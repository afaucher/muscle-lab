# lab.ps1 - opens the Lab window on a body from lab\bodies (human unless you name another). Windows PowerShell 5.1 or pwsh.
# Needs Python with the packages in requirements.txt, in .venv here or in the main checkout this worktree belongs to.
param([string]$Body = "human")
$ErrorActionPreference = "Stop"
$here = $PSScriptRoot; $roots = @($here)
$common = & git -C $here rev-parse --path-format=absolute --git-common-dir
if ($LASTEXITCODE -eq 0 -and $common) { $roots += (Split-Path -Parent $common) }
function Find-First([string]$given, [string]$rel) {
    if ($given -and (Test-Path -LiteralPath $given)) { return $given }
    foreach ($r in $roots) { $p = Join-Path $r $rel; if (Test-Path -LiteralPath $p) { return $p } }
    return $null
}
$python = Find-First $env:MUSCLELAB_PYTHON ".venv\Scripts\python.exe"
if (-not $python) { throw "The Lab needs Python. In this folder run: python -m venv .venv ; .venv\Scripts\pip install -r requirements.txt" }
$engine = Find-First $env:MUSCLELAB_GODOT "godot\build\godot\Godot_v4.7-stable_win64.exe"
if (-not $engine) { throw "Godot is not here yet. Run play.cmd once: it downloads it." }
if (-not (Test-Path -LiteralPath (Join-Path $here "lab\bodies\$Body.json"))) { throw "There is no lab\bodies\$Body.json" }
$env:MUSCLELAB_PYTHON = $python; $game = Join-Path $here "godot"
if (-not (Test-Path -LiteralPath (Join-Path $game ".godot\extension_list.cfg"))) {
    Write-Host "Preparing the project (first time only)..." -ForegroundColor Cyan
    Start-Process -FilePath $engine -ArgumentList @("--path", "`"$game`"", "--headless", "--import") -Wait
}
Start-Process -FilePath $engine -ArgumentList @("--path", "`"$game`"", "--maximized", "res://scripts/lab/lab.tscn", "--", $Body)
