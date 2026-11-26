#Requires -Version 5.1
<#
.SYNOPSIS
  Configure and build AnyPS5 on Windows at max gameplay capability.

.DESCRIPTION
  Uses MinGW-w64 (WinLibs POSIX UCRT), Ninja, and the windows-max-capability
  CMake preset: Release, SPIRV-Tools validation/optimization, and
  -march=x86-64-v3 (AVX2+ hosts such as Intel 12th gen / Zen 2 and newer).

  Builds the relinker and all host system libraries under build-max/.
#>
[CmdletBinding()]
param(
    [switch]$ConfigureOnly,
    [switch]$RelinkerOnly,
    [int]$Jobs = 0
)

$ErrorActionPreference = "Stop"
$RepoRoot = Split-Path -Parent $PSScriptRoot
Set-Location $RepoRoot

function Add-PathFront([string]$Directory) {
    if (-not [string]::IsNullOrWhiteSpace($Directory) -and (Test-Path $Directory)) {
        $env:Path = "$Directory;$env:Path"
    }
}

$machinePath = [System.Environment]::GetEnvironmentVariable("Path", "Machine")
$userPath = [System.Environment]::GetEnvironmentVariable("Path", "User")
$env:Path = "$machinePath;$userPath;$env:Path"

$gcc = Get-Command gcc -ErrorAction SilentlyContinue
if (-not $gcc) {
    throw "gcc not found. Install BrechtSanders.WinLibs.POSIX.UCRT (or MSYS2 UCRT64) and reopen the shell."
}
Add-PathFront (Split-Path $gcc.Source)
Add-PathFront "C:\Program Files\CMake\bin"
Add-PathFront "C:\Program Files\Git\cmd"
Add-PathFront "C:\Program Files\Git\usr\bin"

foreach ($candidate in @(
        "C:\Program Files\Git\ucrt64\etc\ssl\certs\ca-bundle.crt",
        "C:\Program Files\Git\mingw64\etc\ssl\certs\ca-bundle.crt"
    )) {
    if (Test-Path $candidate) {
        $env:SSL_CERT_FILE = $candidate
        break
    }
}

if (-not (Get-Command cmake -ErrorAction SilentlyContinue)) {
    throw "cmake not found. Install Kitware.CMake."
}
if (-not (Get-Command ninja -ErrorAction SilentlyContinue)) {
    throw "ninja not found. Install Ninja-build.Ninja."
}
if (-not (Get-Command bash -ErrorAction SilentlyContinue)) {
    throw "bash not found. Install Git for Windows with the Unix tools."
}

$preset = if ($RelinkerOnly) { "windows-relinker" } else { "windows-max-capability" }
Write-Host "Configuring preset: $preset"
cmake --preset $preset
if ($LASTEXITCODE -ne 0) {
    throw "cmake configure failed with exit code $LASTEXITCODE"
}

if ($ConfigureOnly) {
    Write-Host "Configure finished."
    exit 0
}

if ($Jobs -le 0) {
    $Jobs = [Math]::Max(1, [Environment]::ProcessorCount - 2)
}

Write-Host "Building preset: $preset (jobs=$Jobs)"
cmake --build --preset $preset --parallel $Jobs
if ($LASTEXITCODE -ne 0) {
    throw "cmake build failed with exit code $LASTEXITCODE"
}

if ($RelinkerOnly) {
    $relinker = Join-Path $RepoRoot "build-relinker\core\relinker\relinker.exe"
    Write-Host "Relinker: $relinker"
} else {
    $buildRoot = Join-Path $env:LOCALAPPDATA "AnyPS5\build-max"
    $relinker = Join-Path $buildRoot "core\relinker\relinker.exe"
    $libs = Join-Path $buildRoot "core\libs\libs"
    Write-Host "Relinker: $relinker"
    Write-Host "Host libraries: $libs"
    Write-Host "Place converted title output next to a copy of the libs folder, then run the converted .exe."
}
