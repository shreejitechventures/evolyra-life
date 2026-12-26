$ErrorActionPreference = 'Stop'
$compiler = Join-Path ([Environment]::GetFolderPath('ProgramFilesX86')) 'Inno Setup 6\ISCC.exe'
if (!(Test-Path $compiler)) {
    choco install innosetup --yes --no-progress
    if ($LASTEXITCODE -ne 0) { throw 'Installer tooling unavailable' }
}
& $compiler tools\evolyra.iss
if ($LASTEXITCODE -ne 0) { throw 'Setup compilation failed' }
$setup = (Resolve-Path dist\Evolyra-Life-Windows-x64-Preview.exe).Path
$dest = Join-Path $env:RUNNER_TEMP "EvolyraSmoke-$([guid]::NewGuid())"
$install = Start-Process -FilePath $setup -ArgumentList "/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /DIR=""$dest""" -Wait -PassThru
if ($install.ExitCode -ne 0) { throw 'Silent installation failed' }
foreach ($name in 'evolyra_life.exe','flutter_windows.dll','data\app.so','data\flutter_assets\AssetManifest.bin') {
    if (!(Test-Path (Join-Path $dest $name))) { throw "Missing installed file $name" }
}
$uninstall = Start-Process -FilePath (Join-Path $dest 'unins000.exe') -ArgumentList '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART' -Wait -PassThru
if ($uninstall.ExitCode -ne 0 -or (Test-Path (Join-Path $dest 'evolyra_life.exe'))) { throw 'Uninstall check failed' }
(Get-FileHash -Algorithm SHA256 $setup).Hash | Set-Content -Encoding ascii "$setup.sha256"
