# Canonical Data Sync Script for FATEHEX
# Single source of truth: data/gameData.json
# Syncs to:
#   1) src/data.js (Web prototype)
#   2) godot/data/game_data.json (Godot 4 project)

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$srcJson = Join-Path $root "data\gameData.json"
$webJs   = Join-Path $root "src\data.js"
$godotJson = Join-Path $root "godot\data\game_data.json"

if (-not (Test-Path $srcJson)) {
  throw "Canonical data file not found: $srcJson"
}

# Validate JSON structure
$raw = Get-Content -Raw -Encoding UTF8 $srcJson
$parsed = $raw | ConvertFrom-Json

# 1. Sync to Godot
Copy-Item $srcJson $godotJson -Force

# 2. Sync to Web JS bundle
Set-Content -Encoding UTF8 $webJs ("window.GAME_DATA = " + $raw + ";")

# 3. Verify SHA256 match between canonical JSON and Godot JSON
$h1 = (Get-FileHash $srcJson -Algorithm SHA256).Hash
$h2 = (Get-FileHash $godotJson -Algorithm SHA256).Hash
if ($h1 -ne $h2) {
  throw "SHA256 mismatch after sync!"
}

Write-Host "OK! Synced canonical data/gameData.json -> src/data.js & godot/data/game_data.json"
Write-Host ("Factions: {0} | Units: {1} | Heroes: {2} | Spells: {3} | SHA256: {4}..." -f $parsed.factions.Count, $parsed.units.Count, $parsed.heroes.Count, $parsed.spells.Count, $h1.Substring(0, 12))
