$ErrorActionPreference = 'Stop'
. "$PSScriptRoot/sysml-pr-report.ps1"

function Assert($Condition, [string] $Message) {
    if (-not $Condition) { throw "FAILED: $Message" }
}

$env:GITHUB_REPOSITORY = 'owner/repo'
$script:run = @{
    id = 100; run_attempt = 1; workflow_id = 4; event = 'pull_request'; conclusion = 'success'
    head_branch = 'feature'; head_sha = 'abc'; head_repository = @{ id = 7; full_name = 'fork/repo' }
    pull_requests = @(); html_url = 'https://github.com/owner/repo/actions/runs/100'
}
$script:pr = @{
    number = 12; head = @{ repo = @{ id = 7 }; ref = 'feature'; sha = 'abc' }
    base = @{ repo = @{ full_name = 'owner/repo' } }
}
$script:data = @{
    pr_number = 12; version = 'v1.2.3'
    statuses = @{ validation = '0'; evaluation = '0'; requirements = '0' }
    outputs = @{
        'validation.json' = '{"summary":{"errors":0,"warnings":0,"infos":0,"hints":0},"findings":[]}'
        'validation.stderr' = ''; 'evaluation.txt' = ''; 'evaluation.stderr' = ''
        'requirements.txt' = ''; 'requirements.stderr' = ''
    }
}
$script:toolkitJob = @{ name = 'Validate, evaluate, and verify SysML model'; conclusion = 'success'; steps = @() }
$script:legacyToolkitJob = @{ name = 'Validate and evaluate SysML model'; conclusion = 'success'; steps = @() }
$script:openSysMLJob = @{
    name = 'Validate and evaluate SysML model with OpenSysML'; conclusion = 'failure'
    steps = @(@{ name = 'Enforce validation and requirements'; conclusion = 'failure' })
}

$body = New-Comment $run $data '' @($toolkitJob)
Assert ($body.Contains('v1.2.3') -and $body.Contains('All checks passed.') -and -not $body.Contains('Findings')) 'clean success'
Assert ($body.Contains([string][char]0x2705)) 'green success check mark'
Assert ($body.Contains('[**v1.2.3**](https://github.com/Open-MBEE/sysml-toolkit/releases/tag/v1.2.3)')) 'link resolved toolkit release'
$run.conclusion = 'failure'
$body = New-Comment $run $data '' @($toolkitJob, $openSysMLJob)
Assert ($body.Contains('All checks passed.') -and -not $body.Contains('Checks failed.') -and
    -not $body.Contains('Enforce validation and requirements')) 'OpenSysML failure does not fail toolkit'
$body = New-Comment $run $data '' @($legacyToolkitJob, $openSysMLJob)
Assert ($body.Contains('All checks passed.') -and -not $body.Contains('Checks failed.')) 'legacy toolkit job name is recognized'
$failedToolkitJob = @{ name = $toolkitJob.name; conclusion = 'failure'; steps = @(@{ name = 'Upload report'; conclusion = 'failure' }) }
$body = New-Comment $run $data '' @($failedToolkitJob, $openSysMLJob)
Assert ($body.Contains('Checks failed.') -and $body.Contains('Toolkit job result: **failure**') -and
    $body.Contains('Upload report') -and -not $body.Contains('Enforce validation and requirements')) 'toolkit job failure after successful checks'
$body = New-Comment $run $data '' @($openSysMLJob)
Assert ($body.Contains('Checks failed.') -and $body.Contains('Toolkit job result: **unknown**')) 'missing toolkit job is not reported as success'
$body = New-Comment $run $data '' @($toolkitJob, $toolkitJob)
Assert ($body.Contains('Checks failed.') -and $body.Contains('Toolkit job result: **unknown**')) 'ambiguous toolkit job is not reported as success'
$run.conclusion = 'success'
$data.outputs['validation.json'] = '{"summary":{"errors":0,"warnings":1,"infos":0,"hints":0},"findings":[{"message":"warning @someone <script>"}]}'
$body = New-Comment $run $data '' @($toolkitJob)
Assert (-not $body.Contains('All checks passed.') -and $body.Contains('warning') -and
    -not $body.Contains('@someone') -and -not $body.Contains('<script>')) 'warning and untrusted text'
Assert ($body.Contains([char]::ConvertFromUtf32(0x1f7e0))) 'orange warning indicator'
$data.outputs['validation.json'] = 'not json'
$data.outputs['validation.stderr'] = 'raw validation diagnostics'
$data.outputs['evaluation.txt'] = 'raw evaluation output'
$data.outputs['evaluation.stderr'] = 'raw evaluation diagnostics'
$data.statuses.validation = '1'
$data.statuses.requirements = '1'
$data.outputs['requirements.txt'] = 'requirement violated @someone <script>'
$run.conclusion = 'failure'
$body = New-Comment $run $data '' @(@{ name = $toolkitJob.name; conclusion = 'failure'; steps = @(@{ name = 'Setup'; conclusion = 'failure' }) })
Assert ($body.Contains([string][char]0x274c)) 'red failure cross'
Assert ($body.Contains('invalid') -and -not $body.Contains('not json') -and
    -not $body.Contains('<summary>validation output</summary>') -and $body.Contains('exit 1') -and
    $body.Contains('Setup') -and $body.Contains('/actions/runs/100#summary') -and
    -not $body.Contains('raw validation diagnostics') -and -not $body.Contains('raw evaluation output') -and
    -not $body.Contains('raw evaluation diagnostics') -and $body.Contains('Requirement verification output') -and
    $body.Contains('violated') -and -not $body.Contains('@someone') -and
    -not $body.Contains('<script>')) 'concise failure details with action summary link'
$body = New-Comment $run $null 'artifact missing' @()
Assert ($body.Contains('artifact missing') -and $body.Contains('not completed') -and -not $body.Contains('All checks passed')) 'missing artifact'

$openSysMLData = @{
    pr_number = 12; version = 'v0.13.0'
    statuses = @{ validation = '0'; evaluation = '0'; requirements = '0' }
    outputs = @{
        'opensysml.sarif' = '{"runs":[{"results":[]}]}'
        'opensysml-evaluation.txt' = '$ sysml -e "a::b" .'
        'opensysml-requirement-1.json' = '{"checks":[{"subject":"r::speed","status":"holds","plan":{"standing":"holds (observed: 1 run)"}}]}'
    }
}
$section = New-OpenSysMLSection $run $openSysMLData ''
Assert ($section.Contains('[**v0.13.0**](https://github.com/Open-MBEE/OpenSysML/releases/tag/v0.13.0)') -and
    $section.Contains('All checks passed.') -and -not $section.Contains('| Check |')) 'OpenSysML clean success'
$openSysMLData.statuses.evaluation = '1'
$openSysMLData.outputs['opensysml-evaluation.txt'] = "sysml: evaluation failed: operator '*' @someone <script>"
$openSysMLData.outputs['opensysml-requirement-1.json'] = '{"checks":[{"subject":"r::speed","status":"holds","plan":{"standing":"holds (vacuous: no required constraint)"}}]}'
$section = New-OpenSysMLSection $run $openSysMLData ''
Assert ($section.Contains([char]::ConvertFromUtf32(0x1f7e0)) -and $section.Contains('1 value(s) not evaluated') -and
    $section.Contains('1 hold(s) only vacuously') -and $section.Contains('evaluation failed') -and
    $section.Contains('r::speed') -and -not $section.Contains('@someone') -and
    -not $section.Contains('<script>')) 'OpenSysML warnings and untrusted text'
$openSysMLData.statuses.requirements = '1'
$openSysMLData.outputs['opensysml.sarif'] = '{"runs":[{"results":[{"level":"error","message":{"text":"unresolved name"},"locations":[{"physicalLocation":{"artifactLocation":{"uri":"m.sysml"},"region":{"startLine":3,"startColumn":5}}}]}]}]}'
$openSysMLData.outputs['opensysml-requirement-1.json'] = '{"checks":[{"subject":"r::speed","status":"violated","plan":{"standing":"violated"}}]}'
$section = New-OpenSysMLSection $run $openSysMLData ''
Assert ($section.Contains([string][char]0x274c) -and $section.Contains('1 requirement(s) failed') -and
    $section.Contains('error: m.sysml:3:5 - unresolved name') -and
    $section.Contains('/actions/runs/100#summary')) 'OpenSysML failure details'
$openSysMLData.outputs['opensysml.sarif'] = 'not json'
$section = New-OpenSysMLSection $run $openSysMLData ''
Assert ($section.Contains('invalid') -and -not $section.Contains('not json')) 'OpenSysML invalid results'
$section = New-OpenSysMLSection $run $null 'artifact missing'
Assert ($section.Contains('artifact missing') -and $section.Contains('not completed') -and
    $section.Contains('**unknown**') -and -not $section.Contains('All checks passed')) 'OpenSysML missing artifact'

$realReadReportData = ${function:Read-ReportData}
$fixtureDir = Join-Path ([System.IO.Path]::GetTempPath()) ("sysml-test-" + [guid]::NewGuid())
New-Item -ItemType Directory -Path $fixtureDir | Out-Null
$script:archivePath = Join-Path $fixtureDir 'artifact.zip'
$jsonPath = Join-Path $fixtureDir 'sysml-pr-comment.json'
$data | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath $jsonPath -Encoding utf8NoBOM
Compress-Archive -LiteralPath $jsonPath -DestinationPath $script:archivePath
$script:artifactList = @(@{ id = 5; name = 'sysml-pr-comment-data-1'; expired = $false; size_in_bytes = 1000 })

$env:RUNNER_TEMP = $fixtureDir
$env:PR_NUMBER = '12'
$env:TOOLKIT_VERSION = 'v1.2.3'
$env:VALIDATION_STATUS = '0'
$env:EVALUATION_STATUS = '1'
$env:REQUIREMENTS_STATUS = '1'
Save-ReportData
$collected = Get-Content -Raw (Join-Path $fixtureDir 'sysml-pr-comment.json') | ConvertFrom-Json -AsHashtable
Assert ($collected.pr_number -eq 12 -and $collected.statuses.evaluation -eq '1' -and
    $collected.statuses.requirements -eq '1' -and
    $collected.outputs.Contains('validation.json') -and
    $collected.outputs.Contains('requirements.txt')) 'collect statuses and missing files'

$reportsDir = Join-Path $fixtureDir 'reports'
New-Item -ItemType Directory -Path $reportsDir | Out-Null
Set-Content -LiteralPath (Join-Path $reportsDir 'opensysml-requirement-1.json') -Value '{"checks":[]}'
$env:OPENSYSML_VERSION = 'v0.13.0'
$env:REQUIREMENTS_STATUS = '0'
Push-Location $fixtureDir
try { Save-OpenSysMLData } finally { Pop-Location }
$openSysMLJsonPath = Join-Path $fixtureDir 'opensysml-pr-comment.json'
$collected = Get-Content -Raw $openSysMLJsonPath | ConvertFrom-Json -AsHashtable
Assert ($collected.version -eq 'v0.13.0' -and $collected.statuses.requirements -eq '0' -and
    $collected.outputs.Contains('opensysml.sarif') -and
    $collected.outputs.Contains('opensysml-requirement-1.json')) 'collect OpenSysML statuses and files'
$script:openSysMLArchivePath = Join-Path $fixtureDir 'opensysml-artifact.zip'
Compress-Archive -LiteralPath $openSysMLJsonPath -DestinationPath $script:openSysMLArchivePath
$script:artifactList += @{ id = 6; name = 'opensysml-pr-comment-data-1'; expired = $false; size_in_bytes = 1000 }

$script:prList = @($pr)
$script:currentAttempt = 1
$script:otherRuns = @()
$script:comments = @()
$script:requests = [System.Collections.Generic.List[object]]::new()
function Invoke-GitHub([string] $Path, [string] $Method = 'GET', $Body = $null) {
    if ($Method -ne 'GET') { $script:requests.Add(@{ path = $Path; method = $Method; body = $Body }); return @{} }
    if ($Path -match '/pulls\?') { return $script:prList }
    if ($Path -match '/actions/runs/100$') { return @{ run_attempt = $script:currentAttempt } }
    if ($Path -match '/actions/workflows/4/runs\?') { return @{ workflow_runs = $script:otherRuns } }
    if ($Path -match '/actions/runs/100/artifacts') { return @{ artifacts = $script:artifactList } }
    if ($Path -match '/attempts/1/jobs') { return @{ jobs = @($script:toolkitJob, $script:openSysMLJob) } }
    if ($Path -match '/issues/12/comments\?') { return $script:comments }
    throw "Unexpected API request: $Path"
}
function Invoke-WebRequest {
    param($Uri, $Headers, $OutFile)
    $source = if ($Uri -match '/artifacts/6/zip$') { $script:openSysMLArchivePath } else { $script:archivePath }
    Copy-Item -LiteralPath $source -Destination $OutFile
}
try {
    $result = & $realReadReportData $run 12
    Assert ($result.Data.version -eq 'v1.2.3') 'read valid artifact'
    $result = & $realReadReportData $run 12 'opensysml'
    Assert ($result.Data.version -eq 'v0.13.0' -and
        $result.Data.statuses.requirements -eq '0') 'read valid OpenSysML artifact'
    $result = & $realReadReportData $run 13 'opensysml'
    Assert ($result.Error -like '*Invalid reporting artifact*') 'reject OpenSysML artifact for another PR'
    $result = & $realReadReportData $run 13
    Assert ($result.Error -like '*Invalid reporting artifact*') 'reject artifact for another PR'
    Set-Content -LiteralPath $jsonPath -Value '{invalid' -Encoding utf8NoBOM
    Compress-Archive -LiteralPath $jsonPath -DestinationPath $script:archivePath -Force
    $result = & $realReadReportData $run 12
    Assert ($result.Error -like '*Invalid reporting artifact*') 'reject malformed artifact'
    $script:artifactList = @()
    $result = & $realReadReportData $run 12
    Assert ($result.Error -like '*missing*') 'handle missing artifact'
}
finally {
    Remove-Item -LiteralPath $fixtureDir -Recurse -Force
}
function Read-ReportData($Run, [long] $PrNumber, [string] $Prefix = 'sysml') {
    if ($Prefix -ceq 'opensysml') { return @{ Data = $script:openSysMLData } }
    return @{ Data = $script:data }
}

Assert ((Get-MatchingPr $run).number -eq 12) 'fork PR matches without run association'
$script:prList = @(@{ number = 12; head = @{ repo = @{ id = 8 }; ref = 'feature'; sha = 'abc' }; base = $pr.base })
$failed = $false
try { $null = Get-MatchingPr $run } catch { $failed = $true }
Assert $failed 'reject mismatched fork'
$script:prList = @($pr)
$script:currentAttempt = 2
Assert (-not (Test-CurrentRun $run)) 'reject old attempt'
$script:currentAttempt = 1
$script:otherRuns = @(@{ id = 101; head_repository = $run.head_repository; head_branch = 'feature'; head_sha = 'abc' })
Assert (-not (Test-CurrentRun $run)) 'reject older run'
$script:otherRuns = @()
Publish-Report $run $false
Assert ($requests.Count -eq 1 -and $requests[0].method -eq 'POST') 'create first comment'
Assert ($requests[0].body.body.StartsWith($Marker) -and $requests[0].body.body.Contains('sysml-toolkit: ') -and
    $requests[0].body.body.Contains('OpenSysML: ')) 'one comment reports both tools'
$script:comments = @(@{ id = 99; user = @{ login = 'github-actions[bot]'; type = 'Bot' }; body = "$Marker`nprevious" })
Publish-Report $run $false
Assert ($requests.Count -eq 2 -and $requests[1].method -eq 'PATCH' -and
    $requests[1].path.EndsWith('/issues/comments/99')) 'update existing bot comment'
$script:requests.Clear()
Publish-Report $run $true | Out-Null
Assert ($requests.Count -eq 0) 'preview never writes'
Write-Host 'SysML PR report tests passed.'
