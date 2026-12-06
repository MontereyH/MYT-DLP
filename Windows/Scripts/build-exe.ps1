param(
    [ValidateSet("win-x64", "win-arm64")]
    [string]$Runtime = "win-x64",
    [string]$Configuration = "Release",
    [switch]$NoRestore
)

$ErrorActionPreference = "Stop"

$scriptDir = $PSScriptRoot
$windowsRoot = Resolve-Path (Join-Path $scriptDir "..")
$appProject = Join-Path $windowsRoot "src\MYTDLP\MYTDLP.csproj"
$iconScript = Join-Path $scriptDir "generate-icon.ps1"
$distDir = Join-Path $windowsRoot "dist"
$publishDir = Join-Path $windowsRoot "src\MYTDLP\bin\$Configuration\net10.0-windows\$Runtime\publish"

# Prefer per-user .NET 10 SDK if installed there, otherwise fall back to PATH dotnet
$dotnetExe = Join-Path $env:LOCALAPPDATA "Microsoft\dotnet\dotnet.exe"
if (-not (Test-Path $dotnetExe)) {
    $dotnetExe = "dotnet"
}

Write-Host "==> Generating Neo-Brutalist AppIcon.ico..." -ForegroundColor Yellow
powershell -NoProfile -ExecutionPolicy Bypass -File $iconScript

Write-Host "==> Publishing self-contained single-file MYT-DLP.exe ($Runtime, $Configuration)..." -ForegroundColor Yellow
$publishArgs = @(
    "publish", $appProject,
    "-c", $Configuration,
    "-r", $Runtime,
    "--self-contained", "true",
    "-p:PublishSingleFile=true",
    "-p:IncludeNativeLibrariesForSelfExtract=true",
    "-p:EnableCompressionInSingleFile=true",
    "-p:DebugType=none",
    "-p:DebugSymbols=false"
)
if ($NoRestore) {
    $publishArgs += "--no-restore"
}
& $dotnetExe @publishArgs

if ($LASTEXITCODE -ne 0) {
    throw "dotnet publish failed with exit code $LASTEXITCODE"
}

if (-not (Test-Path $distDir)) {
    New-Item -ItemType Directory -Path $distDir -Force | Out-Null
}

$sourceExe = Join-Path $publishDir "MYT-DLP.exe"
$targetExe = Join-Path $distDir "MYT-DLP.exe"
Copy-Item -Path $sourceExe -Destination $targetExe -Force

$sizeMB = [Math]::Round((Get-Item $targetExe).Length / 1MB, 1)
Write-Host "==> Built standalone executable: $targetExe ($sizeMB MB)" -ForegroundColor Green
