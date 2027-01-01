# coach.ps1 - trains the demon on this PC and decides for itself what to practise next. Windows PowerShell 5.1 or pwsh.
# Start it with coach.cmd and leave it. It works in slices of a few minutes. After each one it looks at how often the demon
# now succeeds, and spends the next slice where the most is still to be gained: often failing, and still improving.
# Every result is kept only if it does better on tries it never practised on. The game picks up what was learned when it starts.
#
# coach\plan.txt (optional, may change at any time) steers it from outside:
#   weight up 3          practise this three times as eagerly; 0 leaves it out
#   next shin_r          practise this in the next slice
#   now shin_r           the same, but break off the slice that is running
#   slice 8              minutes per slice
#   threads 20           processor threads to use, all lessons together
#   lessons 3            how many to practise side by side (left out: one for every 7 threads)
#   use coach_walk_2.exe a newer trainer from godot\bin (only files named coach_walk_N.exe, coach_crawl_N.exe or coach_arms_N.exe)
#   pause                do nothing until this line is gone
#   stop                 finish
# coach\bodies.txt (optional, may change at any time) adds other bodies to the same queue, one per line:
#   four_arms C:\path\to\godot\bodies\four_arms 1.0     a name, its folder (demon.mjb, demon.json, stand.txt, gaits\), how much it matters
# Its lessons are then called four_arms/up, four_arms/run and so on, everywhere: in the plan, the status and the log.
# coach\status.txt shows how things stand, coach\log.txt what was done.
param([string]$Bin = "", [int]$MaxSlices = 0, [double]$Slice = 0)
$ErrorActionPreference = "Stop"
$here = $PSScriptRoot; if ($Bin -eq "") { $Bin = Join-Path $here "godot/bin" }
Set-Location -LiteralPath $here
$dir = Join-Path $here "coach"; New-Item -ItemType Directory -Force $dir | Out-Null; New-Item -ItemType Directory -Force (Join-Path $here "gaits") | Out-Null
$planFile = Join-Path $dir "plan.txt"; $statusFile = Join-Path $dir "status.txt"; $logFile = Join-Path $dir "log.txt"; $memoryFile = Join-Path $dir "memory.json"; $lockFile = Join-Path $dir "running.txt"
$inv = [Globalization.CultureInfo]::InvariantCulture

# what can be practised: file with the result, and how much it matters for the game
$skills = [ordered]@{
    usual = @{ file = "gaits/usual.txt"; weight = 4.0; what = "walking round corners, arms held any way" }
    run = @{ file = "gaits/run.txt"; weight = 6.0; what = "really running: springing from foot to foot" }
    run_copy = @{ file = "gaits/run_copy.txt"; weight = 6.0; what = "really running, going by a recorded stride" }
    stop = @{ file = "gaits/stop.txt"; weight = 6.0; what = "coming to a stand in front of you, out of a run" }
    rush = @{ file = "gaits/rush.txt"; weight = 3.0; what = "running at you" }
    up = @{ file = "gaits/up.txt"; weight = 3.0; what = "getting up after a fall and walking on" }
    crawl = @{ file = "gaits/crawl.txt"; weight = 2.0; what = "rolling over and crawling to you" }
    crawl1 = @{ file = "gaits/crawl1.txt"; weight = 1.5; what = "crawling to you on one arm" }
    half = @{ file = "gaits/half.txt"; weight = 3.0; what = "cut off at the waist, dragging itself to you" }
    rake = @{ file = "gaits/rake.txt"; weight = 1.5; what = "claws drawn back over the shoulder, raked down your face" }
    overhead = @{ file = "gaits/overhead.txt"; weight = 1.0; what = "a blow straight down" }
    backhand = @{ file = "gaits/backhand.txt"; weight = 1.0; what = "a backhand across the face" }
    jab = @{ file = "gaits/jab.txt"; weight = 0.8; what = "a quick straight one" }
    club = @{ file = "gaits/club.txt"; weight = 1.0; what = "swinging an iron pipe" }
    quads_r = @{ file = "gaits/quads_r.txt"; weight = 1.5; what = "limping, front of one thigh gone" }
    glutes_r = @{ file = "gaits/glutes_r.txt"; weight = 1.5; what = "limping, side of one hip gone" }
    shin_r = @{ file = "gaits/shin_r.txt"; weight = 1.5; what = "limping, one shin gone" }
    hamstrings_seized_r = @{ file = "gaits/hamstrings_seized_r.txt"; weight = 1.0; what = "limping, back of one thigh cramped" }
    thigh_all_r = @{ file = "gaits/thigh_all_r.txt"; weight = 0.7; what = "limping, one whole thigh gone" }
    both_quads = @{ file = "gaits/both_quads.txt"; weight = 0.4; what = "walking, front of both thighs gone" }
    leg_dead_r = @{ file = "gaits/leg_dead_r.txt"; weight = 0.4; what = "walking on one dead leg" }
}
foreach ($k in @($skills.Keys)) { $skills[$k].skill = $k; $skills[$k].model = "godot/data/demon.mjb"; $skills[$k].pose = "godot/data/demon.json"; $skills[$k].stand = "godot/native/stand.txt"; $skills[$k].out = "gaits"; $skills[$k].given = "godot/data/gaits" }
# only for a body with a second pair of arms (joints called low_...)
$lowSkills = [ordered]@{
    low_rake = @{ weight = 1.2; what = "claws raked down your face with a lower arm" }
    low_overhead = @{ weight = 0.8; what = "a blow straight down with a lower arm" }
    low_backhand = @{ weight = 0.8; what = "a backhand with a lower arm" }
    low_jab = @{ weight = 0.6; what = "a quick straight one with a lower arm" }
    low_club = @{ weight = 1.0; what = "swinging an iron pipe with a lower arm" }
    crawl4 = @{ weight = 1.5; what = "crawling to you on all four arms, each pair pulling in its own time" }
}
$bodiesFile = Join-Path $dir "bodies.txt"; $human = @($skills.Keys); $bodiesRead = "-"; $memory = @{}
function Bodies {   # the same lessons again for every other body, each with its own files. Looked at before every lesson, so a body can join or leave while the coach runs
    $text = ""; if (Test-Path -LiteralPath $bodiesFile) { try { $text = @(Get-Content -LiteralPath $bodiesFile) -join "`n" } catch { return } }
    if ($text -eq $script:bodiesRead) { return }; $script:bodiesRead = $text
    foreach ($k in @($skills.Keys)) { if ($k -notin $human) { $skills.Remove($k) } }
    foreach ($l in ($text -split "`n")) {
        if ($l.Trim() -notmatch '^([a-z][a-z0-9_]*)\s+(\S+?)[\\/]?(?:\s+([\d.]+))?$') { continue }
        $name = $Matches[1]; $at = $Matches[2] -replace '\\', '/'; $much = $(if ($Matches[3]) { [double]::Parse($Matches[3], $inv) } else { 1.0 })
        $missing = @("demon.mjb", "demon.json", "stand.txt", "gaits" | Where-Object { -not (Test-Path -LiteralPath "$at/$_") }); if ($missing.Count) { Write-Host "Leaving out ${name}: no $($missing -join ', ') in $at" -ForegroundColor Red; continue }
        foreach ($k in $human) { $skills["$name/$k"] = @{ file = "$at/gaits/$k.txt"; weight = $much * $skills[$k].weight; what = "${name}: $($skills[$k].what)"; skill = $k; model = "$at/demon.mjb"; pose = "$at/demon.json"; stand = "$at/stand.txt"; out = "$at/gaits"; given = "" } }
        if (Select-String -LiteralPath "$at/demon.json" -SimpleMatch "low_shoulder_elv" -Quiet) { foreach ($k in $lowSkills.Keys) { $skills["$name/$k"] = @{ file = "$at/gaits/$k.txt"; weight = $much * $lowSkills[$k].weight; what = "${name}: $($lowSkills[$k].what)"; skill = $k; model = "$at/demon.mjb"; pose = "$at/demon.json"; stand = "$at/stand.txt"; out = "$at/gaits"; given = "" } } }
    }
    $m = $null; if (Test-Path -LiteralPath $memoryFile) { try { $m = Get-Content -Raw -LiteralPath $memoryFile | ConvertFrom-Json } catch { } }
    foreach ($k in @($skills.Keys)) { if (-not $memory.ContainsKey($k)) { $memory[$k] = @{ gain = 0.12; slices = 0; last = 0 }; if ($m -and $m.$k) { $memory[$k] = @{ gain = [double]$m.$k.gain; slices = [int]$m.$k.slices; last = [int]$m.$k.last } } } }
}
Bodies
function At($path) { if ([IO.Path]::IsPathRooted($path)) { return $path }; return (Join-Path $here $path) }
function Rate($name) {   # share of tries that succeed, from the result file; 0 if there is none yet
    $f = At $skills[$name].file; $name = $skills[$name].skill; if (-not (Test-Path -LiteralPath $f)) { return 0.0 }
    $n = Select-String -LiteralPath $f -Pattern '^n (\d+)' | Select-Object -First 1; if ($n -and [int]$n.Matches[0].Groups[1].Value -lt 51 -and $name -notlike "run*" -and $name -ne "stop") { return 0.0 }   # from the first trainer, which marked its own homework
    $hit = Select-String -LiteralPath $f -Pattern '^arrived (\d+) of (\d+)' | Select-Object -Last 1
    if (-not $hit) { return 0.0 }; $of = [double]$hit.Matches[0].Groups[2].Value; if ($of -lt 1) { return 0.0 }
    $g = Select-String -LiteralPath $f -Pattern '^grade ([\d.]+)' | Select-Object -Last 1; if ($g) { return [double]::Parse($g.Matches[0].Groups[1].Value, $inv) }   # running: how often he finishes, times how near he comes to the speed wanted
    return [double]$hit.Matches[0].Groups[1].Value / $of
}
function ReadPlan {
    $p = @{ weight = @{}; next = ""; now = ""; slice = 8.0; threads = 0; lessons = 0; walk = ""; crawl = ""; arms = ""; pause = $false; stop = $false; text = "" }
    if (-not (Test-Path -LiteralPath $planFile)) { return $p }
    try { $lines = @(Get-Content -LiteralPath $planFile) } catch { return $p }
    $p.text = $lines -join "`n"
    foreach ($l in $lines) {
        $w = @($l.Trim() -split '\s+'); $v = 0.0
        if ($w[0] -eq "weight" -and $w.Count -ge 3 -and $skills.Contains($w[1]) -and [double]::TryParse($w[2], 'Float', $inv, [ref]$v)) { $p.weight[$w[1]] = [Math]::Max(0, $v) }
        elseif (($w[0] -eq "next" -or $w[0] -eq "now") -and $w.Count -ge 2 -and $skills.Contains($w[1])) { $p[$w[0]] = $w[1] }
        elseif ($w[0] -eq "slice" -and $w.Count -ge 2 -and [double]::TryParse($w[1], 'Float', $inv, [ref]$v)) { $p.slice = [Math]::Min(60, [Math]::Max(1, $v)) }
        elseif ($w[0] -eq "threads" -and $w.Count -ge 2 -and [double]::TryParse($w[1], 'Float', $inv, [ref]$v)) { $p.threads = [int]$v }
        elseif ($w[0] -eq "lessons" -and $w.Count -ge 2 -and [double]::TryParse($w[1], 'Float', $inv, [ref]$v)) { $p.lessons = [int]$v }
        elseif ($w[0] -eq "use" -and $w.Count -ge 2 -and $w[1] -match '^coach_(walk|crawl|arms)_\d+\.exe$') { $p[$Matches[1]] = $w[1] }
        elseif ($w[0] -eq "pause") { $p.pause = $true } elseif ($w[0] -eq "stop") { $p.stop = $true }
    }
    return $p
}
function Newest($kind, $asked) {   # the trainer to run: the one asked for, or the highest number there is
    if ($asked -ne "" -and (Test-Path -LiteralPath (Join-Path $Bin $asked))) { return (Join-Path $Bin $asked) }
    $all = @(Get-ChildItem -LiteralPath $Bin -File | Where-Object { $_.Name -match "^coach_${kind}_(\d+)(\.exe)?$" } | Sort-Object { [int]($_.Name -replace '\D', '') })
    if ($all.Count -eq 0) { throw "There is no coach_${kind} trainer in $Bin" }
    return $all[-1].FullName
}
$turn = 0; foreach ($k in $skills.Keys) { $turn = [Math]::Max($turn, $memory[$k].last) }
$playFile = Join-Path $dir "play.jsonl"; $historyFile = Join-Path $dir "history.csv"
function Seen {   # what went wrong in the games you played, from the game's own log: how often each skill let a demon down. A fall right after a bullet counts for less: that one was yours
    $c = @{}; foreach ($k in $skills.Keys) { $c[$k] = 0.0 }
    if (Test-Path -LiteralPath $playFile) {
        foreach ($l in @(Get-Content -LiteralPath $playFile -Tail 600)) {
            try { $q = $l | ConvertFrom-Json } catch { continue }
            if (-not $q.skill -or -not $c.ContainsKey([string]$q.skill)) { continue }
            if ($q.what -eq "fell") { $c[[string]$q.skill] += $(if ($q.shot) { 0.25 } else { 1.0 }) } elseif ($q.what -eq "tried to get up") { $c["up"] += 0.5 }
        }
    }
    return $c
}
$seen = Seen
function Worth($k, $plan) {   # what a slice on this is worth: importance x how often it still fails x how fast it is improving, and a little more the longer it has waited
    $w = $skills[$k].weight; if ($plan.weight.ContainsKey($k)) { $w = $plan.weight[$k] }
    $all = ($seen.Values | Measure-Object -Sum).Sum; if ($all -ge 5) { $w *= 0.5 + 4 * $seen[$k] / $all }   # what goes wrong most in real play comes first
    $wait = 1 + 0.06 * [Math]::Min(30, $script:turn - $memory[$k].last)
    return $w * (1.02 - (Rate $k)) * (0.02 + $memory[$k].gain) * $wait
}
function Show($plan, $doing) {
    $t = @("Muscle lab coach, $(Get-Date -Format 'yyyy-MM-dd HH:mm')   $doing", "", ("{0,-30}{1,10}{2,9}{3,9}{4,17}   {5}" -f "skill", "succeeds", "slices", "worth", "failed in play", "what it is"))
    foreach ($k in $skills.Keys) { $t += ("{0,-30}{1,9:0}%{2,9}{3,9:0.000}{4,17:0}   {5}" -f $k, (100 * (Rate $k)), $memory[$k].slices, (Worth $k $plan), $seen[$k], $skills[$k].what) }
    $w = @(); foreach ($k in $skills.Keys) { $f = At "$($skills[$k].out)/search/$($skills[$k].skill)_plan.txt"; if (Test-Path -LiteralPath $f) { $h = Select-String -LiteralPath $f -Pattern "^told (.+)" | Select-Object -First 1; if ($h) { $w += ("{0,-30}{1}" -f $k, $h.Matches[0].Groups[1].Value) } } }
    if ($w.Count) { $t += ""; $t += "Where the search is (when one is stuck it starts again from several different places, and drops the weak ones):"; $t += $w }
    foreach ($k in "run", "run_copy") { $f = Join-Path $here "gaits/$k.txt"; if (Test-Path -LiteralPath $f) { $v = @{}; foreach ($l in (Select-String -LiteralPath $f -Pattern '^(finishes|speed|first|after|top|off) ([\d.]+)')) { $v[$l.Matches[0].Groups[1].Value] = [double]::Parse($l.Matches[0].Groups[2].Value, $inv) }
        if ($v.top) { $t += ""; $t += ("{0}: finishes {1:0}%, averages {2:0.00} m/s (goal 1.60): {3:0.00} over the first 3 m, {4:0.00} after that, fastest second {5:0.00}{6}" -f $k, (100 * $v.finishes), $v.speed, $v.first, $v.after, $v.top, $(if ($v.off) { ", joints $([Math]::Round($v.off)) degrees off the recording" } else { "" })) } } }
    $t += ""; $t += "How they fail, lately (read this before giving a stuck one more time):"
    foreach ($k in $skills.Keys) { $f = At $skills[$k].file; if (Test-Path -LiteralPath $f) { $h = Select-String -LiteralPath $f -Pattern "^falls (.+)" | Select-Object -Last 1; if ($h) { $t += ("{0,-30}{1}" -f $k, $h.Matches[0].Groups[1].Value) } } }
    try { Set-Content -LiteralPath $statusFile -Value $t } catch { }
}
if (Test-Path -LiteralPath $lockFile) { $old = 0; [void][int]::TryParse((Get-Content -LiteralPath $lockFile -TotalCount 1), [ref]$old); if ($old -and $old -ne $PID -and (Get-Process -Id $old -ErrorAction SilentlyContinue)) { Write-Host "The coach is already running."; return } }
Set-Content -LiteralPath $lockFile -Value $PID
$cores = [Environment]::ProcessorCount; $usedNext = ""; $done = 0; $begun = 0; $running = @(); $shownAt = Get-Date
Write-Host "Coach started. Leave this window open; close it to stop. How it is going: coach\status.txt" -ForegroundColor Cyan
$born = (Get-Item -LiteralPath $PSCommandPath).LastWriteTime
function Threads($plan) {   # for all lessons together
    if ($plan.threads -gt 0) { return [Math]::Min($plan.threads, $cores) }
    if (@(Get-Process -Name "Godot*" -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowHandle -ne 0 }).Count -gt 0) { return [Math]::Max(1, [int]($cores / 2) - 2) }   # the game is open: leave it room. Tests without a window don't count
    return [Math]::Max(1, $cores - 6)
}
function Doing { if ($running.Count) { return "practising " + (@($running | ForEach-Object { "$($_.pick) ($($_.threads) threads)" }) -join ", ") }; return "nothing yet" }
function Teach($pick, $plan, $threads) {   # starts one lesson and returns what there is to remember about it
    $minutes = if ($Slice -gt 0) { $Slice } else { $plan.slice }
    $before = Rate $pick; $script:turn++; $m = $minutes.ToString("0.##", $inv); $seed = ($script:turn * 97) % 4000
    foreach ($v in "FALLS", "GOOD", "SEEDS", "SEED", "JUDGES", "EACH", "SIGMA", "PER", "THREADS", "ONE", "ALL4") { [Environment]::SetEnvironmentVariable($v, $null) }
    $s = $skills[$pick]; $do = $s.skill   # the lesson, whoever's it is
    if ($do -eq "half") {
        $exe = Newest "crawl" $plan.crawl; $env:THREADS = "$threads"; New-Item -ItemType Directory -Force (At "$($s.out)/search") | Out-Null; $a = $s.model, $s.stand, "half", $m, $s.out
    } elseif ($do -eq "up" -or $do -like "crawl*") {
        $exe = Newest "crawl" $plan.crawl; $env:THREADS = "$threads"; $env:SEED = "$seed"
        if ($do -eq "up") { $env:FALLS = "1"; $env:GOOD = "150"; $env:SEEDS = "12"; $env:JUDGES = "100"; $env:EACH = "2"; $env:SIGMA = "0.3"; $a = $s.model, $s.stand, "up", $m, "$($s.out)/up.txt" }
        else { $env:JUDGES = "1"; $env:PER = $(if ($do -eq "crawl1") { "20" } else { "8" }); if ($do -eq "crawl1") { $env:ONE = "1" }; if ($do -eq "crawl4") { $env:ALL4 = "1" }; $a = $s.model, $s.stand, "whole", $m, $s.out }
    } elseif ($do -in "rake", "overhead", "backhand", "jab", "club" -or $do -like "low_*") {
        $exe = Newest "arms" $plan.arms; $env:THREADS = "$threads"; $env:SEED = "$seed"; $a = $s.model, $s.stand, $do, $m, $s.out
    } else {
        $exe = Newest "walk" $plan.walk; $have = At $s.file; $given = $(if ($s.given) { At "$($s.given)/$do.txt" } else { "" })
        if ($memory[$pick].slices -eq 0 -and $given -and (Test-Path -LiteralPath $given)) { Copy-Item -LiteralPath $given -Destination $have -Force }   # begin from the best limp known so far
        $a = "--model", $s.model, "--pose", $s.pose, "--cases", $do, "--minutes", $m, "--threads", "$threads", "--out", $s.out
    }
    $before = [Math]::Max($before, (Rate $pick)); $memory[$pick].last = $script:turn
    Write-Host ("`n{0:HH:mm}  {1}  ({2}, succeeds {3:0}%, {4} threads)" -f (Get-Date), $pick, $skills[$pick].what, (100 * $before), $threads) -ForegroundColor Yellow
    $p = Start-Process -FilePath $exe -ArgumentList $a -WorkingDirectory $here -NoNewWindow -PassThru; $null = $p.Handle
    try { $p.PriorityClass = "BelowNormal" } catch { }
    return @{ p = $p; pick = $pick; before = $before; t0 = (Get-Date); minutes = $minutes; exe = $exe; threads = $threads; cut = $false }
}
function Finish($r) {   # marks a lesson that has ended
    $k = $r.pick; $mins = ((Get-Date) - $r.t0).TotalMinutes; if (-not $skills.Contains($k)) { return }   # its body has left
    $after = Rate $k; $memory[$k].slices++
    if (-not $r.cut) { $memory[$k].gain = 0.65 * $memory[$k].gain + 0.35 * [Math]::Max(0, $after - $r.before) }
    $memory | ConvertTo-Json | Set-Content -LiteralPath $memoryFile
    $line = "{0:yyyy-MM-dd HH:mm}  {1,-20} {2,3:0}% -> {3,3:0}%  {4:0.0} min  {5}{6}" -f (Get-Date), $k, (100 * $r.before), (100 * $after), $mins, [IO.Path]::GetFileName($r.exe), $(if ($r.cut) { "  (broken off)" } elseif ($r.p.ExitCode) { "  (error $($r.p.ExitCode))" } else { "" })
    if (-not (Test-Path -LiteralPath $historyFile)) { Set-Content -LiteralPath $historyFile -Value "when,skill,before,after,failed_in_play" }
    Add-Content -LiteralPath $historyFile -Value ([string]::Format($inv, "{0:yyyy-MM-dd HH:mm},{1},{2:0.000},{3:0.000},{4:0.0}", (Get-Date), $k, $r.before, $after, $seen[$k]))
    Add-Content -LiteralPath $logFile -Value $line; Write-Host $line -ForegroundColor Green
    if (-not $r.cut -and $mins -lt 0.33) { Start-Sleep -Seconds 20 }   # something is wrong: don't spin
}
function Cut($r) { $r.cut = $true; try { $r.p.Kill() } catch { }; $r.p.WaitForExit() }
while ($true) {
    foreach ($r in @($running)) { if (-not $r.p.HasExited -and ((Get-Date) - $r.t0).TotalMinutes -gt 3 * $r.minutes + 15) { Cut $r } }
    $ended = @($running | Where-Object { $_.p.HasExited }); $running = @($running | Where-Object { -not $_.p.HasExited }); foreach ($r in $ended) { Finish $r; $done++ }
    if ($MaxSlices -gt 0 -and $done -ge $MaxSlices -and $running.Count -eq 0) { Show $plan "finished"; break }
    $updated = (Get-Item -LiteralPath $PSCommandPath).LastWriteTime -ne $born
    if ($updated -and $running.Count -eq 0) {   # a newer coach has arrived: hand over to it once every lesson has ended
        Write-Host "The coach was updated; carrying on with the new one." -ForegroundColor Cyan
        Remove-Item -LiteralPath $lockFile -ErrorAction SilentlyContinue; & $PSCommandPath @PSBoundParameters; return
    }
    Bodies; $plan = ReadPlan
    if ($plan.stop -or $plan.pause) { foreach ($r in $running) { Cut $r; Finish $r }; $running = @() }
    if ($plan.stop) { Show $plan "stopped, as the plan says"; Write-Host "Stopped: the plan says so."; break }
    if ($plan.pause) { Show $plan "paused, as the plan says"; Start-Sleep -Seconds 15; continue }
    $total = Threads $plan; $many = if ($plan.lessons -gt 0) { $plan.lessons } else { [int][Math]::Floor($total / 7) }; $many = [Math]::Max(1, [Math]::Min($many, $total))
    $order = "$($plan.now)|$($plan.next)|$($plan.text)"; $busy = @($running | ForEach-Object { $_.pick }); $asked = ""
    if (($plan.now -or $plan.next) -and $order -ne $usedNext) { $asked = if ($plan.now) { $plan.now } else { $plan.next }; if ($asked -in $busy) { $usedNext = $order; $asked = "" } }
    if ($asked -and $plan.now -and $running.Count -ge $many) { $least = @($running | Sort-Object { Worth $_.pick $plan })[0]; Cut $least; Finish $least; $running = @($running | Where-Object { $_ -ne $least }) }   # "now": make room for it
    $free = $total - ($running | ForEach-Object { $_.threads } | Measure-Object -Sum).Sum
    if (-not $updated -and $running.Count -lt $many -and $free -ge 1 -and ($MaxSlices -le 0 -or $begun -lt $MaxSlices)) {
        $seen = Seen; $pick = $asked; if ($asked) { $usedNext = $order }
        if (-not $pick) { $top = 0.0; $busy = @($running | ForEach-Object { $_.pick }); foreach ($k in $skills.Keys) { if ($k -in $busy) { continue }; $v = Worth $k $plan; if ($v -gt $top) { $top = $v; $pick = $k } } }
        if ($pick) { $share = [Math]::Max(1, [int][Math]::Floor($free / ($many - $running.Count))); $running += Teach $pick $plan $share; $begun++; $shownAt = Get-Date; Show $plan (Doing); continue }
    }
    if (((Get-Date) - $shownAt).TotalMinutes -gt 5) { $shownAt = Get-Date; Show $plan (Doing) }
    Start-Sleep -Seconds 3
}
Remove-Item -LiteralPath $lockFile -ErrorAction SilentlyContinue
