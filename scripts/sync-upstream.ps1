<#
.SYNOPSIS
    Rebases the local Windows 10 fork onto upstream/main and validates the MSIX.
.DESCRIPTION
    Requires a clean win10 branch. A bounded local recovery branch is updated before
    rebasing. Nothing is pushed unless -Push is supplied.
#>
[CmdletBinding()]
param([switch]$Push)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$repoRoot = Split-Path $PSScriptRoot -Parent
Push-Location $repoRoot
try {
    $changes = @(git status --porcelain)
    if ($LASTEXITCODE -ne 0) { throw 'Unable to read Git status.' }
    if ($changes.Count -ne 0) { throw 'Working tree is not clean. Commit or stash changes first.' }

    $branch = (git branch --show-current).Trim()
    if ($branch -ne 'win10') { throw "Expected branch 'win10'; current branch is '$branch'." }

    $upstreamUrl = git remote get-url upstream 2>$null
    if ($LASTEXITCODE -ne 0) {
        git remote add upstream https://github.com/RyanEwen/ImmichDrive.git
        if ($LASTEXITCODE -ne 0) { throw 'Unable to add the upstream remote.' }
    }
    elseif (($upstreamUrl.Trim()) -ne 'https://github.com/RyanEwen/ImmichDrive.git') {
        throw "Unexpected upstream URL: $($upstreamUrl.Trim())"
    }

    git fetch upstream main --tags
    if ($LASTEXITCODE -ne 0) { throw 'Fetching upstream/main failed.' }

    git merge-base --is-ancestor upstream/main HEAD
    $ancestorResult = $LASTEXITCODE
    if ($ancestorResult -eq 0) {
        Write-Host 'win10 is already based on the latest upstream/main.' -ForegroundColor Green
        return
    }
    if ($ancestorResult -ne 1) { throw 'Unable to compare win10 with upstream/main.' }

    $recoveryBranch = 'backup/win10-before-last-rebase'
    git branch -f $recoveryBranch HEAD
    if ($LASTEXITCODE -ne 0) { throw 'Unable to create the recovery branch.' }
    Write-Host "Recovery point: $recoveryBranch" -ForegroundColor DarkCyan

    git -c user.name=Decidetto -c user.email=5384177+Decidetto@users.noreply.github.com `
        rebase upstream/main
    if ($LASTEXITCODE -ne 0) {
        Write-Warning 'Rebase stopped on a conflict. Resolve it and continue, or run: git rebase --abort'
        exit 1
    }

    & .\ImmichDriveMSIX\build-msix.ps1 -NoSign -Platform x64 -Configuration Release
    if ($LASTEXITCODE -ne 0) {
        throw "MSIX validation failed. Recovery point remains at '$recoveryBranch'."
    }

    git diff --exit-code
    if ($LASTEXITCODE -ne 0) { throw 'Validation unexpectedly changed tracked files.' }

    if ($Push) {
        $originUrl = (git remote get-url origin).Trim()
        if ($originUrl -ne 'https://github.com/Decidetto/ImmichDrive.git') {
            throw "Refusing to push to unexpected origin: $originUrl"
        }
        git push --force-with-lease origin win10
        if ($LASTEXITCODE -ne 0) { throw 'Push failed; origin/win10 was left untouched.' }
        Write-Host 'Validated rebased branch pushed to origin/win10.' -ForegroundColor Green
    }
    else {
        Write-Host 'Validated locally. Review the result, then push with:' -ForegroundColor Green
        Write-Host '  git push --force-with-lease origin win10'
    }
}
finally {
    Pop-Location
}
