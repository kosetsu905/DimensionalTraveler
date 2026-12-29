[CmdletBinding()]
param(
    [string] $Godot = 'godot',
    [switch] $SteamSelf,
    [switch] $Render,
    [ValidateRange(0, 10000)]
    [int] $StressGames = 0
)
$ErrorActionPreference = 'Stop'
$project = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
$engine = (Get-Command -Name $Godot -CommandType Application -ErrorAction Stop | Select-Object -First 1).Source
$logs = Join-Path $project '.godot/tests'
New-Item -Path $logs -ItemType Directory -Force | Out-Null

function Invoke-GodotVerification {
    param([string] $Name, [string] $Options, [int] $Seconds = 180, [switch] $Graphics)
    $path = Join-Path $logs "$Name.log"
    $display = if ($Graphics) { "" } else { "--headless " }
    $arguments = "$($display)--path . --log-file .godot/tests/$Name.log $Options"
    $process = Start-Process -FilePath $engine -ArgumentList $arguments -WorkingDirectory $project -WindowStyle Hidden -PassThru
    if (-not $process.WaitForExit($Seconds * 1000)) {
        $process.Kill()
        throw "Timed out in $Name. Inspect $path"
    }
    $result = Get-Content -LiteralPath $path -Encoding UTF8
    $engineErrors = $result -match 'ERROR:|WARNING:|SCRIPT ERROR|Assertion failed|Failed to initialize'
    $last = ($result | Where-Object { $_.Trim() } | Select-Object -Last 1)
    $passed = $Name -eq 'import' -or ($last -match '0 failures$| OK$')
    if ($Name -eq 'steam_self') { $passed = $last -match 'six rounds, scoring, leave OK$' }
    if ($process.ExitCode -ne 0 -or $engineErrors -or -not $passed) {
        if ($engineErrors) { $engineErrors | Select-Object -First 15 | Write-Host }
        $result | Select-Object -Last 15 | Write-Host
        throw "Godot check failed in $Name. Inspect $path"
    }
    if ($Name -ne 'import') {
        $result | Select-String -Pattern '0 failures$| OK$|snapshots checked' | ForEach-Object { Write-Host $_.Line }
    }
}

Invoke-GodotVerification -Name 'import' -Options '--import'
$scenes = @(Get-ChildItem -LiteralPath $PSScriptRoot -Filter '*_test.tscn' -File | Sort-Object -Property Name)
if (-not $scenes.Count) { throw 'No test scenes found.' }
foreach ($scene in $scenes) {
    $name = $scene.BaseName -replace '_test$', ''
    Invoke-GodotVerification -Name $name -Options "--quit-after 1500 res://tests/$($scene.Name)"
}
if ($Render) {
    foreach ($name in @('invites', 'layout', 'trade', 'shop', 'base_full', 'responses', 'archive', 'notices')) {
        Invoke-GodotVerification -Name "screen-$name" -Graphics -Options "--quit-after 1500 res://tests/$($name)_test.tscn -- --capture"
    }
}
if ($StressGames) {
    Invoke-GodotVerification -Name 'stress' -Seconds (180 + $StressGames) -Options "--quit-after 2000 res://tests/matches_test.tscn -- --host-only --first=5035 --matches=$StressGames"
}
if ($SteamSelf) {
    Invoke-GodotVerification -Name 'steam_self' -Options '--quit-after 4500 --script res://tests/steam_smoke.gd -- --steam-self'
}
Write-Host "Passed $($scenes.Count) scenes. Logs in $logs"
