param([switch]$Smoke, [switch]$RunDreamChecker, [string]$DreamChecker)
$ErrorActionPreference = 'Stop'
$doctorArgs = @('-3','-B','-X','utf8',(Join-Path $PSScriptRoot 'repo/doctor.py'))
if ($Smoke) { $doctorArgs += '--smoke' }
if ($RunDreamChecker) { $doctorArgs += '--run-dreamchecker' }
if ($DreamChecker) { $doctorArgs += @('--dreamchecker',$DreamChecker) }
& py @doctorArgs
$statusCode = $LASTEXITCODE
& (Join-Path $PSScriptRoot 'repo/local-only.ps1') -Action check
if ($statusCode -ne 0) { throw 'Some tools are unavailable. See FAIL above.' }
