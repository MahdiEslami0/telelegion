; Inno Setup script for the Windows installer.
; Built by .github/workflows/windows-release.yml:
;   iscc /DAppVersion=1.0.0 /DSourceDir=<release dir> /DOutputDir=<dir> telelegion.iss
; The in-app updater runs the resulting setup with
;   /SILENT /CLOSEAPPLICATIONS /RESTARTAPPLICATIONS

#ifndef AppVersion
  #define AppVersion "0.0.0"
#endif

[Setup]
; Fixed AppId: keeps upgrades in place. Never change it.
AppId={{6B0C4D7E-3A52-4C1F-9E1B-7A5D2C8F4E19}
AppName=Telelegion
AppVersion={#AppVersion}
AppPublisher=Telelegion
AppPublisherURL=https://github.com/MahdiEslami0/telelegion
AppUpdatesURL=https://github.com/MahdiEslami0/telelegion/releases
DefaultDirName={localappdata}\Programs\Telelegion
DefaultGroupName=Telelegion
DisableProgramGroupPage=yes
; Per-user install: no admin prompt, and the updater can replace files.
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
OutputDir={#OutputDir}
OutputBaseFilename=Telelegion-{#AppVersion}-windows-x64-setup
SetupIconFile=..\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\telelegion.exe
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
CloseApplications=yes
RestartApplications=yes

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"

[Files]
Source: "{#SourceDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{group}\Telelegion"; Filename: "{app}\telelegion.exe"
Name: "{autodesktop}\Telelegion"; Filename: "{app}\telelegion.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\telelegion.exe"; Description: "{cm:LaunchProgram,Telelegion}"; Flags: nowait postinstall skipifsilent
