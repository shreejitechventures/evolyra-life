# Sign the launcher, installer and embedded uninstaller with an existing trusted publisher key.
# Certificate must be accessible through the current user's Windows certificate store.
param(
  [Parameter(Mandatory=$true)][string]$Thumbprint,
  [Parameter(Mandatory=$true)][string]$ExpectedSubject,
  [Parameter(Mandatory=$true)][string]$TimestampUrl,
  [string]$ProjectDir = (Join-Path $PSScriptRoot '../diary-app/windows')
)
$ErrorActionPreference='Stop'
$Thumbprint = $Thumbprint.Replace(' ','').ToUpperInvariant()
if($Thumbprint -notmatch '^[A-F0-9]{40}$'){throw 'Invalid certificate thumbprint'}
if($TimestampUrl -notmatch '^https?://[A-Za-z0-9./:_-]+$'){throw 'Use your certificate provider’s RFC 3161 timestamp URL.'}
$cert=Get-Item "Cert:\CurrentUser\My\$Thumbprint"
if(!$cert.HasPrivateKey -or $cert.Subject -ne $ExpectedSubject -or $cert.NotAfter -lt (Get-Date)){throw 'Publisher certificate does not match, is expired or has no private key'}
$eku=$cert.Extensions | Where-Object {$_.Oid.Value -eq '2.5.29.37'}
if(!$eku -or !($eku.EnhancedKeyUsages | Where-Object {$_.Value -eq '1.3.6.1.5.5.7.3.3'})){throw 'Certificate does not permit code signing'}
$kits=Join-Path ([Environment]::GetFolderPath('ProgramFilesX86')) 'Windows Kits\10\bin'
$signtool=(Get-ChildItem $kits -Recurse -Filter signtool.exe | Where-Object {$_.FullName -like '*\x64\*'} | Sort-Object FullName -Descending | Select-Object -First 1).FullName
if(!$signtool){throw 'Windows SDK SignTool not found'}
$compiler=Join-Path ([Environment]::GetFolderPath('ProgramFilesX86')) 'Inno Setup 6\ISCC.exe'
if(!(Test-Path $compiler)){throw 'Inno Setup 6 is required'}
function Verify([string]$File){
  & $signtool verify /pa /all /v $File
  if($LASTEXITCODE -ne 0){throw "Authenticode trust verification failed: $File"}
  $s=Get-AuthenticodeSignature $File
  if($s.Status -ne 'Valid' -or $s.SignerCertificate.Subject -ne $ExpectedSubject -or !$s.TimeStamperCertificate){throw "Publisher or timestamp verification failed: $File"}
}
Push-Location $ProjectDir
try{
  $launcher=(Resolve-Path publish/EvolyraLifeDiary.exe).Path
  & $signtool sign /sha1 $Thumbprint /fd SHA256 /tr $TimestampUrl /td SHA256 $launcher
  if($LASTEXITCODE -ne 0){throw 'Launcher signing failed'}
  Verify $launcher
  # Inno replaces $q with quotes and $f with the signed file. It signs both installer and uninstaller.
  $command='$q'+$signtool+'$q sign /sha1 '+$Thumbprint+' /fd SHA256 /tr '+$TimestampUrl+' /td SHA256 $q$f$q'
  & $compiler '/DSignedRelease=1' ("/SEvolyraSign="+$command) evolyra-diary.iss
  if($LASTEXITCODE -ne 0){throw 'Signed installer build failed'}
  Verify (Resolve-Path dist/Evolyra-Life-1.2.0-Windows-x64.exe).Path
}finally{Pop-Location}
