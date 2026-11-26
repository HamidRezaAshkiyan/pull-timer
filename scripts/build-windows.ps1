#Requires -Version 7.0
[CmdletBinding()]
param(
    [ValidateSet('Debug', 'Release')]
    [string]$Configuration = 'Release',

    [ValidateSet('x64', 'ARM64')]
    [string]$Platform = 'x64',

    [switch]$SkipTests
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$RepoRoot = Split-Path -Parent $PSScriptRoot
$WindowsDir = Join-Path $RepoRoot 'windows'
$TestsProject = Join-Path $WindowsDir 'tests/PullTimer.Core.Tests/PullTimer.Core.Tests.csproj'
$AppProject = Join-Path $WindowsDir 'src/PullTimer.App/PullTimer.App.csproj'

if (-not $SkipTests) {
    Write-Host '==> Running PullTimer.Core.Tests...' -ForegroundColor Cyan
    dotnet test $TestsProject -c $Configuration
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
}

Write-Host "==> Building PullTimer.App ($Configuration | $Platform)..." -ForegroundColor Cyan
dotnet build $AppProject -c $Configuration "-p:Platform=$Platform"
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

Write-Host '==> Done! PullTimer for Windows built successfully.' -ForegroundColor Green
