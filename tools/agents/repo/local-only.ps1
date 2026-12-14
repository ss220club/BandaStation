param([ValidateSet('install','check')][string]$Action = 'check')
. (Join-Path $PSScriptRoot '../lib/common.ps1')
$paths = @(':(icase).codex', ':(icase)task_state', ':(icase).AGENTS/local')
$tracked = @(& git -C $WorkspaceRoot ls-files -- $paths)
if ($LASTEXITCODE -ne 0) { throw 'Cannot inspect Git index.' }
if ($tracked.Count) { throw ('Local runtime files are tracked/staged; preserve the index and remove them explicitly: '+($tracked -join ', ')) }

function Get-AgentGitPath([string]$Name) {
    $path = [string](& git -C $WorkspaceRoot rev-parse --git-path $Name)
    if ($LASTEXITCODE -ne 0) { throw ('Cannot resolve Git path: '+$Name) }
    if (-not [IO.Path]::IsPathRooted($path)) { $path = Join-Path $WorkspaceRoot $path }
    Assert-AgentPath $path -AllowMissing
    return $path
}

if ($Action -eq 'install') {
    $excludePath = Get-AgentGitPath 'info/exclude'
    $begin = '# BEGIN BandaStation agent runtime'
    $end = '# END BandaStation agent runtime'
    $rules = @('/.codex/','/task_state/','/.AGENTS/local/','/.agents/local/')
    $existing = if (Test-Path -LiteralPath $excludePath) { [IO.File]::ReadAllText($excludePath, $agentUtf8) } else { '' }
    if ($existing.Contains($begin) -ne $existing.Contains($end)) { throw 'Incomplete existing runtime exclude block.' }
    if (-not $existing.Contains($begin)) {
        [IO.Directory]::CreateDirectory((Split-Path -Parent $excludePath)) | Out-Null
        [IO.File]::AppendAllText($excludePath, ("`n`n"+$begin+"`n"+($rules -join "`n")+"`n"+$end+"`n"), $agentUtf8)
    }
}
foreach ($probe in @('.codex/config.toml','task_state/probe/TODO.md','.AGENTS/local/probe.md','.agents/local/probe.md')) {
    & git -C $WorkspaceRoot check-ignore --quiet --no-index -- $probe
    if ($LASTEXITCODE -ne 0) { throw ('Missing local runtime exclusion: '+$probe) }
}
foreach ($probe in @('AGENTS.md','.AGENTS/templates/PLAN.md','tools/agents/setup-tools.ps1')) {
    & git -C $WorkspaceRoot check-ignore --quiet --no-index -- $probe
    if ($LASTEXITCODE -eq 0) { throw ('Shared toolkit sources must remain visible to Git: '+$probe) }
    if ($LASTEXITCODE -ne 1) { throw ('Cannot inspect source visibility: '+$probe) }
}
Write-Output 'PASS: shared toolkit sources are visible; runtime paths ignored and absent from the index.'

# Index safety is checked independently of whether we own the user's Git hook.
& git -C $WorkspaceRoot config --get core.hooksPath | Out-Null
if ($LASTEXITCODE -eq 0) {
    Write-Warning 'Custom core.hooksPath is preserved. Automatic guard unverified; integrate .AGENTS/templates/pre-commit manually.'
    return
}
if ($LASTEXITCODE -ne 1) { throw 'Cannot inspect core.hooksPath.' }
$hookPath = Get-AgentGitPath 'hooks/pre-commit'
$guard = [IO.File]::ReadAllText((Local-Path '.AGENTS/templates/pre-commit'), $agentUtf8).Replace("`r`n","`n")
$mapCommand = 'exec tools/hooks/pre-commit.hook "$@"'+"`n"
$current = if (Test-Path -LiteralPath $hookPath) { [Text.Encoding]::UTF8.GetString([IO.File]::ReadAllBytes($hookPath)) }
if ($current -ceq $guard) { Write-Output 'PASS: runtime pre-commit guard installed.'; return }
if ($current -ceq ($guard+$mapCommand)) { Write-Output 'PASS: runtime guard and mapmerge installed.'; return }
$mapOnly = $current -ceq ("#!/bin/sh`n"+$mapCommand)
# Upgrade only the exact old v2 template. A marker alone can survive edits.
if ($null -ne $current -and -not $mapOnly -and
    (File-Hash $hookPath) -ne '67ac6d9f01d3365543799b2c0d8d24a742e3f58dd10edcdddb49a59ed2ca3aaa') {
    Write-Warning 'Custom pre-commit hook is preserved. Automatic guard unverified; integrate .AGENTS/templates/pre-commit manually.'
    return
}
if ($Action -eq 'check') {
    Write-Warning 'Current guard not installed. Run tools/agents/repo/local-only.ps1 -Action install to install or upgrade it.'
    return
}
if ($mapOnly) { $guard += $mapCommand }
Write-Utf8 $hookPath $guard
Write-Output 'PASS: runtime pre-commit guard installed; existing mapmerge preserved.'
