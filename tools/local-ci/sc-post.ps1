# Local version of .github/workflows/sc-post.yml. -EvidenceArtifact is a local directory (for example
# the evidence_artifact path from SC-Provenance.ps1). Creating the GitHub Release changes GitHub and
# runs only with -Publish, on a tag checkout; without it the dry run lists what would be attached.
# Without -PublicKey, RELEASE_SIGNING_PUBLIC_KEY comes from Get-LocalCiSecret.
[CmdletBinding()]
param(
    [bool]$CreateGithubRelease = $true,
    [string]$EvidenceArtifact = '',
    [string]$PublicKey = '',
    [string]$RepositoryRoot = (Get-Location).Path,
    [switch]$Publish
)

$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'LocalCi.psm1')
$yaml = Join-Path $PSScriptRoot '..' '..' '.github' 'workflows' 'sc-post.yml'
$artifactPath = if ($EvidenceArtifact) { [IO.Path]::GetFullPath($EvidenceArtifact) } else { '' }

Invoke-LocalCiRun -Name 'sc-post' -RepositoryRoot $RepositoryRoot -Publish:$Publish {
    $evidenceDir = Join-Path $env:RUNNER_TEMP 'evidence'
    $publicKeyPem = if ($PublicKey -or -not $EvidenceArtifact) { $PublicKey } else { Get-LocalCiSecret -Name 'RELEASE_SIGNING_PUBLIC_KEY' -Required }
    Invoke-LocalCiStep -Name 'Write release summary' -Yaml $yaml | Out-Null

    Invoke-LocalCiStep -Name 'Download release evidence' -If ($EvidenceArtifact -ne '') {
        if (-not (Test-Path -LiteralPath $artifactPath -PathType Container)) { throw "Evidence directory not found: $artifactPath" }
        New-Item -ItemType Directory -Path $evidenceDir -Force | Out-Null
        Copy-Item -Path (Join-Path $artifactPath '*') -Destination $evidenceDir -Recurse -Force
    } | Out-Null

    # Release audit: the evidence must verify against the release signing key, this
    # repository and commit, and this run's workflow before it is published.
    Invoke-LocalCiStep -Name 'Verify release evidence' -If ($EvidenceArtifact -ne '') {
        & (Join-Path $PSScriptRoot 'actions' 'release-evidence.ps1') -Mode 'verify' -EvidencePath $evidenceDir `
            -PublicKey $publicKeyPem -ExpectedWorkflowRef $env:GITHUB_WORKFLOW_REF
    } | Out-Null

    # Local stand-in for softprops/action-gh-release: create the release, or add the files to it.
    $dryRun = {
        Write-Host "GitHub Release $env:GITHUB_REF_NAME in $env:GITHUB_REPOSITORY (generated notes, latest)"
        if ($EvidenceArtifact) { Get-ChildItem -LiteralPath $evidenceDir -File | ForEach-Object { Write-Host "  attach $($_.Name)" } }
    }
    Invoke-LocalCiStep -Name 'Create GitHub Release' -RequiresPublish -DryRun $dryRun -If ($CreateGithubRelease -and $env:GITHUB_REF -like 'refs/tags/*') {
        $tag = $env:GITHUB_REF_NAME
        $files = if ($EvidenceArtifact) { @(Get-ChildItem -LiteralPath $evidenceDir -File | ForEach-Object FullName) } else { @() }
        if ($EvidenceArtifact -and $files.Count -eq 0) { throw "No evidence files found in $evidenceDir." }
        gh release view $tag --repo $env:GITHUB_REPOSITORY *> $null
        if ($LASTEXITCODE -ne 0) {
            gh release create $tag @files --repo $env:GITHUB_REPOSITORY --verify-tag --generate-notes --title $tag --latest
        }
        elseif ($files.Count -gt 0) {
            gh release upload $tag @files --repo $env:GITHUB_REPOSITORY --clobber
        }
    } | Out-Null
}
