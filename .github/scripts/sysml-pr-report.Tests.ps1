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
    statuses = @{ validation = '0'; evaluation = '0' }
    outputs = @{
        'validation.json' = '{"summary":{"errors":0,"warnings":0,"infos":0,"hints":0},"findings":[]}'
        'validation.stderr' = ''; 'evaluation.txt' = ''; 'evaluation.stderr' = ''
    }
}

$body = New-Comment $run $data '' @()
Assert ($body.Contains('v1.2.3') -and $body.Contains('All checks passed.') -and -not $body.Contains('Findings')) 'clean success'
Assert ($body.Contains([string][char]0x2705)) 'green success check mark'
Assert ($body.Contains('[**v1.2.3**](https://github.com/Open-MBEE/sysml-toolkit/releases/tag/v1.2.3)')) 'link resolved toolkit release'
$data.outputs['validation.json'] = '{"summary":{"errors":0,"warnings":1,"infos":0,"hints":0},"findings":[{"message":"warning @someone <script>"}]}'
$body = New-Comment $run $data '' @()
Assert (-not $body.Contains('All checks passed.') -and $body.Contains('warning') -and
    -not $body.Contains('@someone') -and -not $body.Contains('<script>')) 'warning and untrusted text'
Assert ($body.Contains([char]::ConvertFromUtf32(0x1f7e0))) 'orange warning indicator'
$data.outputs['validation.json'] = 'not json'
$data.outputs['validation.stderr'] = 'raw validation diagnostics'
$data.outputs['evaluation.txt'] = 'raw evaluation output'
$data.outputs['evaluation.stderr'] = 'raw evaluation diagnostics'
$data.statuses.validation = '1'
$run.conclusion = 'failure'
$body = New-Comment $run $data '' @(@{ name = 'Validate'; steps = @(@{ name = 'Setup'; conclusion = 'failure' }) })
Assert ($body.Contains([string][char]0x274c)) 'red failure cross'
Assert ($body.Contains('invalid') -and -not $body.Contains('not json') -and
    -not $body.Contains('<summary>validation output</summary>') -and $body.Contains('exit 1') -and
    $body.Contains('Setup') -and $body.Contains('/actions/runs/100#summary') -and
    -not $body.Contains('raw validation diagnostics') -and -not $body.Contains('raw evaluation output') -and
    -not $body.Contains('raw evaluation diagnostics')) 'concise failure details with action summary link'
$body = New-Comment $run $null 'artifact missing' @()
Assert ($body.Contains('artifact missing') -and $body.Contains('not completed') -and -not $body.Contains('All checks passed')) 'missing artifact'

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
Save-ReportData
$collected = Get-Content -Raw (Join-Path $fixtureDir 'sysml-pr-comment.json') | ConvertFrom-Json -AsHashtable
Assert ($collected.pr_number -eq 12 -and $collected.statuses.evaluation -eq '1' -and
    $collected.outputs.Contains('validation.json')) 'collect statuses and missing files'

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
    if ($Path -match '/attempts/1/jobs') { return @{ jobs = @() } }
    if ($Path -match '/issues/12/comments\?') { return $script:comments }
    throw "Unexpected API request: $Path"
}
function Invoke-WebRequest {
    param($Uri, $Headers, $OutFile)
    Copy-Item -LiteralPath $script:archivePath -Destination $OutFile
}
try {
    $result = & $realReadReportData $run 12
    Assert ($result.Data.version -eq 'v1.2.3') 'read valid artifact'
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
    Remove-Item -LiteralPath $script:archivePath, $jsonPath -Force
    Remove-Item -LiteralPath $fixtureDir -Force
}
function Read-ReportData($Run, [long] $PrNumber) { return @{ Data = $script:data } }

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
$script:comments = @(@{ id = 99; user = @{ login = 'github-actions[bot]'; type = 'Bot' }; body = "$Marker`nprevious" })
Publish-Report $run $false
Assert ($requests.Count -eq 2 -and $requests[1].method -eq 'PATCH' -and
    $requests[1].path.EndsWith('/issues/comments/99')) 'update existing bot comment'
$script:requests.Clear()
Publish-Report $run $true | Out-Null
Assert ($requests.Count -eq 0) 'preview never writes'
Write-Host 'SysML PR report tests passed.'
