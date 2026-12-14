# Offline verification in dedicated TEMP fixtures; no product build or package download.
param([switch]$Maps)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'lib/common.ps1')
& py -3 -B (Join-Path $PSScriptRoot 'tests/check-content.py')
if ($LASTEXITCODE -ne 0) { throw 'Agent content/inspector checks failed.' }
foreach ($script in Get-ChildItem -LiteralPath $PSScriptRoot -Recurse -File -Filter '*.ps1') {
    $tokens = $null; $errors = $null
    [Management.Automation.Language.Parser]::ParseFile($script.FullName, [ref]$tokens, [ref]$errors) | Out-Null
    if ($errors.Count) { throw ('PowerShell syntax: '+$script.Name+' '+$errors[0].Message) }
}
$node = Find-Node
foreach ($script in Get-ChildItem -LiteralPath $PSScriptRoot -Recurse -File | Where-Object { $_.Extension -in @('.cjs','.mjs') }) {
    & $node --check $script.FullName
    if ($LASTEXITCODE -ne 0) { throw ('JavaScript syntax: '+$script.Name) }
}
Write-Output 'PASS: agent PowerShell and JavaScript syntax'

$stage = New-AgentTemporaryDirectory
try {
    $fixtureRoot = Join-Path $stage 'workspace'
    $fixtureTools = Join-Path $fixtureRoot 'tools/agents/tasks'
    $fixtureState = Join-Path $fixtureRoot 'task_state'
    $fixtureLegacy = Join-Path $fixtureRoot '.AGENTS/local'
    [IO.Directory]::CreateDirectory($fixtureTools) | Out-Null
    [IO.Directory]::CreateDirectory((Join-Path $fixtureRoot '.AGENTS')) | Out-Null
    Copy-Item -LiteralPath (Local-Path '.AGENTS/templates') -Destination (Join-Path $fixtureRoot '.AGENTS/templates') -Recurse
    foreach ($script in @('new-task.ps1','task.ps1','task-paths.ps1')) {
        Copy-Item -LiteralPath (Join-Path $PSScriptRoot ('tasks/'+$script)) -Destination (Join-Path $fixtureTools $script)
    }
    $create = Join-Path $fixtureTools 'new-task.ps1'
    $read = Join-Path $fixtureTools 'task.ps1'
    $empty = (& $read -Action list) -join "`n"
    if (-not $empty.Contains('No local tasks.') -or (Test-Path -LiteralPath $fixtureState)) { throw 'Empty listing wrote state or failed.' }
    $title = 'Literal {{TASK_ID}} $name'
    & $create -TaskId test-agent-state -Title $title -Plan -Decisions -Evidence | Out-Null
    $created = Join-Path $fixtureState 'test-agent-state'
    if (@(Get-ChildItem -LiteralPath $created -File).Count -ne 4) { throw 'Task template set changed.' }
    foreach ($file in Get-ChildItem -LiteralPath $created -File) {
        if (-not [IO.File]::ReadAllText($file.FullName, $agentUtf8).Contains($title)) { throw 'Title was expanded or lost.' }
    }
    $before = File-Hash (Join-Path $created 'TODO.md')
    $rejected = $false
    try { & $create -TaskId test-agent-state -Title overwrite | Out-Null } catch { $rejected = $true }
    if (-not $rejected -or (File-Hash (Join-Path $created 'TODO.md')) -ne $before) { throw 'Existing task was overwritten.' }
    $rejected = $false
    try { & $create -TaskId '../escape' -Title invalid | Out-Null } catch { $rejected = $true }
    if (-not $rejected) { throw 'Task path traversal was accepted.' }
    $listing = (& $read -Action list) -join "`n"
    if (-not $listing.Contains('test-agent-state | active |')) { throw 'Listing lost ID/status.' }
    $resume = (& $read -Action resume -TaskId test-agent-state) -join "`n"
    if (-not $resume.Contains($title) -or (File-Hash (Join-Path $created 'TODO.md')) -ne $before) { throw 'Resume changed or lost state.' }
    foreach ($parameters in @(@{Action='resume'}, @{Action='resume';TaskId='missing-task'})) {
        $rejected = $false
        try { & $read @parameters | Out-Null } catch { $rejected = $true }
        if (-not $rejected) { throw 'Resume silently selected/created a task.' }
    }
    Write-Output 'PASS: task creation, literal title, no overwrite, path bounds, explicit read-only resume'

    & $create -TaskId small-task -Title 'One file' | Out-Null
    $small = Join-Path $fixtureState 'small-task'
    if (@(Get-ChildItem -LiteralPath $small -File).Count -ne 1) { throw 'Default task must only create TODO.' }
    $smallTodo = Join-Path $small 'TODO.md'
    [IO.Directory]::CreateDirectory((Join-Path $fixtureState 'map-tools')) | Out-Null
    [IO.Directory]::CreateDirectory((Join-Path $fixtureState 'other-artifacts')) | Out-Null
    foreach ($line in @('Status done. Verified.', '# Done', '- **Status:** `completed`', 'Done. Checked.',
                         ('done '+[char]0x2014+' checked'))) {
        Write-Utf8 $smallTodo $line
        $done = @(& $read -Action list -Status done)
        if ($done.Count -ne 1 -or $done[0] -notlike 'small-task | done |*') { throw ('Unrecognized task status: '+$line) }
    }
    Write-Utf8 $smallTodo "# Active sessions`n- [x] Done with step one."
    if (@(& $read -Action list -Status unknown).Count -ne 1) { throw 'Task title mistaken for status.' }
    Write-Utf8 $smallTodo "# Development`n- Status: blocked`n- [x] Done with step one."
    $listed = @(& $read -Action list)
    if ($listed.Count -ne 2 -or -not ($listed -like 'small-task | blocked |*')) { throw 'Task listing included artifacts or lost status.' }
    if (@(& $read -Action list -Status done).Count) { throw 'Task filter ignored.' }
    Write-Output 'PASS: minimal TODO, explicit status, legacy labels, filtering and artifact exclusion'

    [IO.Directory]::CreateDirectory($fixtureLegacy) | Out-Null
    $minimal = Join-Path $fixtureLegacy 'legacy-minimal'
    Write-Utf8 (Join-Path $minimal 'TODO.md') 'Status: active'
    & $read -Action migrate -TaskId legacy-minimal | Out-Null
    if ((File-Hash (Join-Path $minimal 'TODO.md')) -ne (File-Hash (Join-Path $fixtureState 'legacy-minimal/TODO.md'))) {
        throw 'Migration of a TODO-only task changed its contents.'
    }
    $legacy = Join-Path $fixtureLegacy 'legacy-task'
    Copy-Item -LiteralPath $created -Destination $legacy -Recurse
    Write-Utf8 (Join-Path $legacy 'helpers/continue.ps1') '# required helper'
    $legacyHashes = @{}
    foreach ($file in Get-ChildItem -LiteralPath $legacy -File -Recurse) {
        $legacyHashes[$file.FullName.Substring($legacy.Length+1)] = File-Hash $file.FullName
    }
    $legacyResume = (& $read -Action resume -TaskId legacy-task) -join "`n"
    if (-not $legacyResume.Contains($legacy) -or -not $legacyResume.Contains('-Action migrate')) { throw 'Legacy resume lost migration instruction.' }
    $rejected = $false
    try { & $create -TaskId legacy-task -Title duplicate | Out-Null } catch { $rejected = $true }
    if (-not $rejected) { throw 'New task shadowed legacy state.' }
    & $read -Action migrate -TaskId legacy-task | Out-Null
    $migrated = Join-Path $fixtureState 'legacy-task'
    foreach ($relative in $legacyHashes.Keys) {
        if ((File-Hash (Join-Path $legacy $relative)) -ne $legacyHashes[$relative] -or
            (File-Hash (Join-Path $migrated $relative)) -ne $legacyHashes[$relative]) { throw ('Migration changed/lost '+$relative) }
    }
    $rejected = $false
    try { & $read -Action migrate -TaskId legacy-task | Out-Null } catch { $rejected = $true }
    if (-not $rejected) { throw 'Repeated migration overwrote state.' }
    Write-Utf8 (Join-Path $migrated 'TODO.md') "# Current state sentinel`n- Status: done`n"
    $listing = @(& $read -Action list | Where-Object { $_ -like 'legacy-task |*' })
    if ($listing.Count -ne 1 -or -not $listing[0].Contains('| done |')) { throw 'Listing duplicated task or used stale legacy state.' }
    $resume = (& $read -Action resume -TaskId legacy-task) -join "`n"
    if (-not $resume.Contains('Current state sentinel') -or -not $resume.Contains($migrated)) { throw 'Resume selected stale state.' }
    Write-Output 'PASS: byte-preserving legacy migration with helpers; no overwrite; current state precedence'

    $redirect = Join-Path $fixtureLegacy 'redirected-task'
    try {
        New-Item -ItemType Junction -Path $redirect -Target $legacy | Out-Null
        foreach ($action in @('resume','migrate')) {
            $rejected = $false
            try { & $read -Action $action -TaskId redirected-task | Out-Null } catch { $rejected = $true }
            if (-not $rejected) { throw ('Redirected task accepted by '+$action) }
        }
        if (Test-Path -LiteralPath (Join-Path $fixtureState 'redirected-task')) { throw 'Rejected migration left state.' }
    } finally {
        if (Test-Path -LiteralPath $redirect) {
            if (-not $redirect.StartsWith($fixtureRoot+'\', [StringComparison]::OrdinalIgnoreCase) -or
                (Get-Item -LiteralPath $redirect -Force).LinkType -ne 'Junction') { throw 'Unexpected junction cleanup target' }
            [IO.Directory]::Delete($redirect)
        }
    }
    $incomplete = Join-Path $fixtureLegacy 'copy-failure-task'
    Copy-Item -LiteralPath $legacy -Destination $incomplete -Recurse
    $locked = [IO.File]::Open((Join-Path $incomplete 'TODO.md'), 'Open', 'ReadWrite', 'None')
    try {
        $rejected = $false
        try { & $read -Action migrate -TaskId copy-failure-task | Out-Null } catch { $rejected = $true }
        if (-not $rejected -or (Test-Path -LiteralPath (Join-Path $fixtureState 'copy-failure-task'))) { throw 'Failed migration left partial state.' }
    } finally { $locked.Dispose() }
    & $read -Action migrate -TaskId copy-failure-task | Out-Null
    if ((File-Hash (Join-Path $fixtureState 'copy-failure-task/TODO.md')) -ne (File-Hash (Join-Path $incomplete 'TODO.md'))) { throw 'Migration retry lost content.' }
    Write-Output 'PASS: redirected tasks rejected; interrupted copy cleans its partial destination; retry succeeds'
} finally { Remove-AgentTemporaryDirectory $stage }
Write-Output 'PASS: temporary task fixture cleanup'

& py -3 -B (Join-Path $PSScriptRoot 'tests/test_setup.py')
if ($LASTEXITCODE -ne 0) { throw 'MCP configuration/runtime tests failed.' }
& py -3 -B (Join-Path $PSScriptRoot 'tests/test_migration.py')
if ($LASTEXITCODE -ne 0) { throw 'MCP migration tests failed.' }
& py -3 -B (Join-Path $PSScriptRoot 'tests/test-toolkit.py')
if ($LASTEXITCODE -ne 0) { throw 'Portable installer checks failed.' }
& (Join-Path $PSScriptRoot 'repo/local-only.ps1') -Action check
if ($Maps) {
    $cache = if ($env:TG_BOOTSTRAP_CACHE) { $env:TG_BOOTSTRAP_CACHE } else { Local-Path 'tools/bootstrap/.cache' }
    $pins = [IO.File]::ReadAllText((Local-Path 'dependencies.sh'))
    if ($pins -notmatch '(?m)^export PYTHON_VERSION=(\d+\.\d+\.\d+)\s*$') { throw 'Missing PYTHON_VERSION.' }
    $python = Join-Path $cache ('python-'+$Matches[1]+'/python.exe')
    if (-not (Test-Path -LiteralPath $python)) { throw 'Project Python missing. Prepare tools/bootstrap/python.bat first.' }
    & $python -B -X utf8 -m unittest discover -s (Join-Path $PSScriptRoot 'tests') -p 'test_map_*.py'
    if ($LASTEXITCODE -ne 0) { throw 'Map tests failed.' }
} else { Write-Output 'SKIP: map Python tests (use -Maps with the cached project Python).' }
Write-Output 'Offline checks only. Run tools/agents/doctor.ps1 for installed MCP status and -Smoke for real calls.'
