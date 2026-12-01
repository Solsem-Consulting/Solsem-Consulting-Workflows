# Local version of .github/workflows/SC-Provenance.yml. -ReleaseArtifact is a local directory with
# exactly the published files. RELEASE_SIGNING_KEY and RELEASE_SIGNING_PASSWORD are required and come
# from Get-LocalCiSecret. The evidence lands in <run directory>/artifacts/release-evidence; the
# evidence_artifact output is that path. -EvidenceRetentionDays has no local meaning.
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$ReleaseArtifact,
    [Parameter(Mandatory)][string]$ProductName,
    [Parameter(Mandatory)][string]$ReleaseVersion,
    [string]$ReleaseTag = '',
    [string]$SbomArchives = '*.zip',
    [string]$CandidateDigest = '',
    [Parameter(Mandatory)][string]$PublicKey,
    [int]$EvidenceRetentionDays = 30,
    [string]$RepositoryRoot = (Get-Location).Path,
    [switch]$Publish
)

$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'LocalCi.psm1')
$yaml = Join-Path $PSScriptRoot '..' '..' '.github' 'workflows' 'SC-Provenance.yml'
$artifactPath = [IO.Path]::GetFullPath($ReleaseArtifact)

Invoke-LocalCiRun -Name 'SC-Provenance' -RepositoryRoot $RepositoryRoot -Publish:$Publish {
    $releaseDir = Join-Path $env:RUNNER_TEMP 'release'
    $evidenceDir = Join-Path $env:RUNNER_TEMP 'evidence'
    $uploadDir = Join-Path (Get-LocalCiRun).Directory 'artifacts' 'release-evidence'

    Invoke-LocalCiStep -Name 'Download published release files' {
        if (-not (Test-Path -LiteralPath $artifactPath -PathType Container)) { throw "Release directory not found: $artifactPath" }
        New-Item -ItemType Directory -Path $releaseDir -Force | Out-Null
        Copy-Item -Path (Join-Path $artifactPath '*') -Destination $releaseDir -Recurse -Force
    } | Out-Null

    Invoke-LocalCiStep -Name 'Create signed SBOM, checksums, and provenance' -Environment @{
        RELEASE_SIGNING_KEY      = Get-LocalCiSecret -Name 'RELEASE_SIGNING_KEY' -Required
        RELEASE_SIGNING_PASSWORD = Get-LocalCiSecret -Name 'RELEASE_SIGNING_PASSWORD' -Required
    } {
        & (Join-Path $PSScriptRoot 'actions' 'release-evidence.ps1') -Mode 'create' -ReleasePath $releaseDir -EvidencePath $evidenceDir `
            -Product $ProductName -Version $ReleaseVersion -Tag $ReleaseTag -SbomArchives $SbomArchives `
            -CandidateDigest $CandidateDigest -PublicKey $PublicKey
    } | Out-Null

    Invoke-LocalCiStep -Name 'Upload release evidence' {
        if (-not (Get-ChildItem -LiteralPath $evidenceDir -File -ErrorAction Ignore)) { throw "No files found in $evidenceDir." }
        New-Item -ItemType Directory -Path $uploadDir -Force | Out-Null
        Copy-Item -Path (Join-Path $evidenceDir '*') -Destination $uploadDir -Recurse -Force
        Write-Host "Evidence artifact: $uploadDir"
    } | Out-Null

    Invoke-LocalCiStep -Name 'Write evidence summary' -Yaml $yaml -Environment @{ EVIDENCE_DIR = $evidenceDir } | Out-Null

    [pscustomobject]@{ evidence_artifact = $uploadDir }
}
