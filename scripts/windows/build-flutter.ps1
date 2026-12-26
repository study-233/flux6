param(
    [string]$FlutterSdk = $env:FREEV6_FLUTTER_SDK,
    [string]$MakeNsis = 'makensis',
    [string]$Python = 'python',
    [switch]$NoInstaller,
    [switch]$NoPortable,
    [switch]$OfflinePub,
    [switch]$SkipChecks
)
$ErrorActionPreference = 'Stop'
$checkout = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
$flutter = if ($FlutterSdk) { Join-Path $FlutterSdk 'bin/flutter.bat' } else { 'flutter' }
function Invoke-Checked([string]$Program, [string[]]$Arguments) {
    & $Program @Arguments
    if ($LASTEXITCODE -ne 0) { throw "$Program exited with $LASTEXITCODE" }
}
# Compile the snapshot that accompanies the binaries, even with -SkipChecks.
$stage = Join-Path $checkout ('build/win-' + [Guid]::NewGuid().ToString('N').Substring(0,12))
Invoke-Checked $Python @((Join-Path $PSScriptRoot 'package_source.py'),$stage)
$root = Join-Path $stage 'Flux6'
$project = Join-Path $root 'apps/android'
$release = Get-Content (Join-Path $root 'apps/windows/release.json') -Raw | ConvertFrom-Json
$version = $release.version
$isPatch = $version -match '^\d+\.\d+\.\d+\.[1-9]\d*$'
$buildName = if ($isPatch) { $version -replace '\.(\d+)$', '-patch.$1' } else { $version }
$productVersion = if ($isPatch) { $version } else { "$version.0" }
$output = Join-Path $stage 'artifacts'
$destination = Join-Path $checkout "dist/windows/$version-unified"
if (Test-Path $destination) { throw "Release already exists at $destination" }
New-Item -ItemType Directory -Force $output | Out-Null
Push-Location $project
try {
    $sdk = (& $flutter --version --machine | Out-String | ConvertFrom-Json).frameworkVersion
    if ($LASTEXITCODE -ne 0) { throw 'Cannot identify Flutter SDK' }
    $expected = & $Python (Join-Path $root 'scripts/version.py') --flutter-sdk
    if ($LASTEXITCODE -ne 0 -or -not $expected -or $sdk -ne $expected) {
        throw "Expected Flutter $expected, found $sdk"
    }
    $pub = @('pub', 'get', '--enforce-lockfile')
    if ($OfflinePub) { $pub += '--offline' }
    Invoke-Checked $flutter $pub
    if (-not $SkipChecks) {
        Invoke-Checked $flutter @('analyze','--no-pub','--no-fatal-infos')
        Invoke-Checked $flutter @(
            'test','--no-pub',
            'test/common/freev6_test.dart','test/common/release_reset_test.dart','test/common/warp_setup_test.dart',
            'test/core/protocol_contract_test.dart','test/common/migration_test.dart',
            'test/models/config_test.dart','test/views/dashboard/layout_test.dart',
            'test/views/dashboard/network_speed_test.dart','test/providers/setup_action_test.dart'
        )
    }
    Invoke-Checked $flutter @('build','windows','--release','--no-pub','--dart-define=APP_ENV=stable',"--build-name=$buildName","--build-number=$($release.build)")
    $bundle = Join-Path $project 'build/windows/x64/runner/Release'
    foreach ($required in @('freev6-desktop.exe','FlClashCore.exe','Flux6HelperService.exe','manifest.json','data/app.so')) {
        if (-not (Test-Path (Join-Path $bundle $required) -PathType Leaf)) { throw "Missing $required" }
    }
    if (-not $SkipChecks) {
        $env:FRB_DART_LOAD_EXTERNAL_LIBRARY_NATIVE_LIB_DIR = $bundle
        Invoke-Checked $flutter @('test','--no-pub','--dart-define=FLUX6_NATIVE_SMOKE=true','test/integration/desktop_profile_test.dart')
    }
    $manifest = Get-Content (Join-Path $bundle 'manifest.json') -Raw | ConvertFrom-Json
    if ((Get-FileHash (Join-Path $bundle 'FlClashCore.exe')).Hash -ine $manifest.coreSha256) {
        throw 'Packaged core does not match the helper manifest'
    }
    Copy-Item (Join-Path $project 'LICENSE') (Join-Path $bundle 'LICENSE-FlClash')
    Copy-Item (Join-Path $root 'third_party/licenses') (Join-Path $bundle 'licenses') -Recurse
    Copy-Item (Join-Path $project 'plugins/prism_ui/LICENSE') (Join-Path $bundle 'licenses/Prism-LICENSE')
    Copy-Item (Join-Path $project 'plugins/prism_ui/NOTICE') (Join-Path $bundle 'licenses/Prism-NOTICE')
    Copy-Item (Join-Path $project 'core/Clash.Meta/LICENSE') (Join-Path $bundle 'licenses/Mihomo-LICENSE')
    if (-not $NoPortable) {
        Compress-Archive (Join-Path $bundle '*') (Join-Path $output "Flux6-$version-windows-amd64.zip")
    }
    if (-not $NoInstaller) {
        $uninstall = Join-Path $stage 'uninstall-files.nsh'
        $lines = [Collections.Generic.List[string]]::new()
        foreach ($file in Get-ChildItem $bundle -Recurse -File) {
            $relative = $file.FullName.Substring($bundle.Length + 1).Replace('$','$$')
            $lines.Add('Delete "$INSTDIR\' + $relative + '"')
        }
        foreach ($dir in Get-ChildItem $bundle -Recurse -Directory | Sort-Object { $_.FullName.Length } -Descending) {
            $relative = $dir.FullName.Substring($bundle.Length + 1).Replace('$','$$')
            $lines.Add('RMDir "$INSTDIR\' + $relative + '"')
        }
        [IO.File]::WriteAllLines($uninstall,$lines,[Text.UTF8Encoding]::new($true))
        $setup = Join-Path $output "Flux6-$version-windows-amd64-setup.exe"
        Invoke-Checked $MakeNsis @('/INPUTCHARSET','UTF8',"/DVERSION=$version","/DPRODUCT_VERSION=$productVersion","/DREPO=$root","/DBUNDLE=$bundle","/DOUTPUT=$setup","/DUNINSTALL_FILES=$uninstall",(Join-Path $root 'apps/windows/installer/flutter.nsi'))
        # The 0.1.x helper accepts only three fields. Keep its last compatible
        # version.json on the release when publishing a four-field patch.
        if (-not $isPatch) {
            & (Join-Path $root 'scripts/windows/write-update-manifest.ps1') -Version $version -Installer $setup
        }
    }
    Move-Item -LiteralPath (Join-Path $stage 'source.zip') -Destination (Join-Path $output "Flux6-$version-source.zip")
    Invoke-Checked $Python @((Join-Path $root 'scripts/windows/test-packaging.py'),(Join-Path $output "Flux6-$version-source.zip"))
    New-Item -ItemType Directory -Force (Split-Path $destination) | Out-Null
    [IO.Directory]::Move($output,$destination)
    Write-Output $destination
} finally { Pop-Location }
# Only the newly created scratch directory remains after moving the release.
try { [IO.Directory]::Delete($stage, $true) }
catch { Write-Warning "Could not remove temporary build directory $stage. $($_.Exception.Message)" }
