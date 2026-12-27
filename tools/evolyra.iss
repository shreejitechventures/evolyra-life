#define Root "..\app\build\windows\x64\runner\Release"
[Setup]
AppId={{41F6F0E8-C3A9-4B2C-B7B0-9A53B932DA62}
AppName=Evolyra Life
AppVersion=0.2.0
AppPublisher=Shreeji Tech Ventures
DefaultDirName={localappdata}\Programs\Evolyra Life
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
UninstallDisplayIcon={app}\evolyra_life.exe
OutputDir=..\dist
OutputBaseFilename=Evolyra-Life-Windows-x64-Preview
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
[Files]
Source: "{#Root}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs
[Icons]
Name: "{autoprograms}\Evolyra Life"; Filename: "{app}\evolyra_life.exe"; AppUserModelID: "ShreejiTechVentures.EvolyraLife.Planner"
