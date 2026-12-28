#define Root "publish"
[Setup]
AppId={{882749F9-4800-4DAA-9961-4165A2C9E0FA}
AppName=Evolyra Life (Diary)
AppVersion=1.2.0
AppPublisher=Shreeji Tech Ventures
DefaultDirName={localappdata}\Programs\Evolyra Life Diary
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
UninstallDisplayIcon={app}\EvolyraLifeDiary.exe
OutputDir=dist
#ifdef SignedRelease
OutputBaseFilename=Evolyra-Life-1.2.0-Windows-x64
SignTool=EvolyraSign
SignedUninstaller=yes
#else
OutputBaseFilename=Evolyra-Life-1.2.0-Windows-x64-unsigned
#endif
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
SetupIconFile=icon.ico
[Files]
Source: "{#Root}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs
[Icons]
Name: "{autoprograms}\Evolyra Life (Diary)"; Filename: "{app}\EvolyraLifeDiary.exe"; AppUserModelID: "ShreejiTechVentures.EvolyraLife.Diary"
