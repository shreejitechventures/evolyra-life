# Creates an unsigned MSIX for Microsoft Store submission (NOT a sideload package).
# When real Partner Center identifiers are absent, the output is explicitly for QA only.
param(
    [string]$PackageName=$env:WINDOWS_STORE_PACKAGE_NAME,
    [string]$Publisher=$env:WINDOWS_STORE_PUBLISHER,
    [string]$PublisherDisplayName=$env:WINDOWS_STORE_PUBLISHER_DISPLAY_NAME,
    [string]$ProjectDir=(Join-Path $PSScriptRoot '../diary-app/windows')
)
$ErrorActionPreference='Stop'
$realIdentity=![string]::IsNullOrWhiteSpace($PackageName) -or ![string]::IsNullOrWhiteSpace($Publisher) -or ![string]::IsNullOrWhiteSpace($PublisherDisplayName)
if($realIdentity){
    if([string]::IsNullOrWhiteSpace($PackageName) -or [string]::IsNullOrWhiteSpace($Publisher) -or [string]::IsNullOrWhiteSpace($PublisherDisplayName)){throw 'Set all three exact Partner Center identity values'}
    if($PackageName -notmatch '^[A-Za-z0-9.-]{3,50}$'){throw 'Invalid Store package identity name'}
}
Push-Location $ProjectDir
$stage=Join-Path ([IO.Path]::GetTempPath()) ('EvolyraMSIX-'+[guid]::NewGuid())
$unpacked=$stage+'-verify'
try{
    if(!(Test-Path publish/EvolyraLifeDiary.exe)){throw 'Build the Windows Release host first'}
    $kits=Join-Path ([Environment]::GetFolderPath('ProgramFilesX86')) 'Windows Kits\10\bin'
    $makeappx=(Get-ChildItem $kits -Recurse -Filter makeappx.exe | Where-Object {$_.FullName -like '*\x64\*'} | Sort-Object FullName -Descending | Select-Object -First 1).FullName
    if(!$makeappx){throw 'Install Windows SDK MakeAppx'}
    New-Item -ItemType Directory -Path $stage,(Join-Path $stage 'StoreAssets') -Force | Out-Null
    Copy-Item publish/* $stage -Recurse -Force
    [xml]$manifest=Get-Content msix/AppxManifest.xml -Raw
    $ns=New-Object System.Xml.XmlNamespaceManager($manifest.NameTable)
    $ns.AddNamespace('p','http://schemas.microsoft.com/appx/manifest/foundation/windows10')
    if($realIdentity){
        $identity=$manifest.SelectSingleNode('/p:Package/p:Identity',$ns)
        $identity.SetAttribute('Name',$PackageName);$identity.SetAttribute('Publisher',$Publisher)
        $manifest.SelectSingleNode('/p:Package/p:Properties/p:PublisherDisplayName',$ns).InnerText=$PublisherDisplayName
    }
    $manifest.Save((Join-Path $stage 'AppxManifest.xml'))
    Add-Type -AssemblyName System.Drawing
    $logo=[Drawing.Image]::FromFile((Resolve-Path ../www/icon-512.png).Path)
    try{
        foreach($asset in @(@{Name='StoreLogo.png';Size=50},@{Name='Square150x150Logo.png';Size=150},@{Name='Square44x44Logo.png';Size=44})){
            $bmp=[Drawing.Bitmap]::new([int]$asset.Size,[int]$asset.Size)
            $g=[Drawing.Graphics]::FromImage($bmp)
            try{$g.InterpolationMode=[Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic;$g.DrawImage($logo,0,0,$asset.Size,$asset.Size);$bmp.Save((Join-Path $stage ('StoreAssets\'+$asset.Name)),[Drawing.Imaging.ImageFormat]::Png)}
            finally{$g.Dispose();$bmp.Dispose()}
        }
    }finally{$logo.Dispose()}
    New-Item -ItemType Directory -Path dist -Force | Out-Null
    $filename=if($realIdentity){'Evolyra-Life-1.2.0-Store-submission-unsigned.msix'}else{'Evolyra-Life-1.2.0-Store-QA-unsigned.msix'}
    $output=Join-Path (Get-Location).Path ('dist\'+$filename)
    & $makeappx pack /d $stage /p $output /o
    if($LASTEXITCODE -ne 0){throw 'MakeAppx packaging failed'}
    & $makeappx unpack /p $output /d $unpacked /o
    if($LASTEXITCODE -ne 0){throw 'MSIX unpack validation failed'}
    Get-ChildItem ../www -File | ForEach-Object{
      if((Get-FileHash $_.FullName).Hash -ne (Get-FileHash (Join-Path $unpacked ('www\'+$_.Name))).Hash){throw "MSIX asset mismatch: $_"}
    }
    if(!(Test-Path (Join-Path $unpacked 'EvolyraLifeDiary.exe'))){throw 'MSIX launcher missing'}
    Write-Host "Created $filename. Not signed; Store signs only after certification."
}finally{
    Remove-Item $stage,$unpacked -Recurse -Force -ErrorAction SilentlyContinue
    Pop-Location
}
