[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [ValidateNotNullOrWhiteSpace()]
    [string] $Message
)

$ErrorActionPreference = 'Stop'

$branchRef = git -C $PSScriptRoot symbolic-ref --quiet HEAD
if ($LASTEXITCODE -ne 0) {
    throw 'Check out a local branch before pushing.'
}

$upstream = git -C $PSScriptRoot for-each-ref --format='%(upstream:remotename) %(upstream:remoteref)' -- $branchRef
if ($LASTEXITCODE -ne 0) {
    throw "Could not read the upstream for $branchRef."
}

$remote, $targetRef = $upstream -split ' ', 2
if (!$remote -or $remote -eq '.' -or $targetRef -notlike 'refs/heads/*') {
    throw "Configure a remote upstream branch for $branchRef before pushing."
}

$urls = @(git -C $PSScriptRoot remote get-url --push --all $remote)
if ($LASTEXITCODE -ne 0 -or $urls.Count -ne 1 -or
    $urls[0] -notmatch '^(https://github\.com/|git@github\.com:)bischmau/DruidWatch(\.git)?/?$') {
    throw 'Configure the upstream push URL for bischmau/DruidWatch before publishing.'
}
$target = "$remote/$($targetRef.Substring('refs/heads/'.Length))"
if (!$PSCmdlet.ShouldProcess($target, "Commit local changes on $branchRef and push")) {
    return
}

git -C $PSScriptRoot add --all -- .
if ($LASTEXITCODE -ne 0) {
    throw "Git add failed with exit code $LASTEXITCODE. Push was skipped."
}

$stagedChanges = git -C $PSScriptRoot diff --cached --name-only --
if ($LASTEXITCODE -ne 0) {
    throw 'Could not check for staged changes.'
}
if ($stagedChanges) {
    & (Join-Path $PSScriptRoot 'Check-DruidWatch.ps1')
    git -C $PSScriptRoot commit -m $Message
    if ($LASTEXITCODE -ne 0) {
        throw "Git commit failed with exit code $LASTEXITCODE. Push was skipped."
    }
}

git -C $PSScriptRoot push --no-follow-tags -- $remote "${branchRef}:${targetRef}"
if ($LASTEXITCODE -ne 0) {
    throw "Git push failed with exit code $LASTEXITCODE. The commit is available locally."
}
