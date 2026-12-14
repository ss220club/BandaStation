param([switch]$Repair, [switch]$ConfigOnly, [switch]$WithMaps, [string]$BrowserSeed, [string]$RipgrepSeed, [string]$MapsSeed)
$ErrorActionPreference = 'Stop'
$setupArguments = @('-3','-B',(Join-Path $PSScriptRoot 'setup/setup-tools.py'))
if ($Repair) { $setupArguments += '--repair' }
if ($ConfigOnly) { $setupArguments += '--config-only' }
if ($WithMaps) { $setupArguments += '--with-maps' }
if ($MapsSeed) { $setupArguments += @('--maps-seed',$MapsSeed) }
if ($BrowserSeed) { $setupArguments += @('--browser-seed',$BrowserSeed) }
if ($RipgrepSeed) { $setupArguments += @('--ripgrep-seed',$RipgrepSeed) }
& py @setupArguments
if ($LASTEXITCODE -ne 0) { throw 'Agent runtime/config setup failed.' }
