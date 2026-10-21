#ifndef MyAppVersion
  #define MyAppVersion "1.0.2"
#endif

[Setup]
; NOTE: The value of AppId uniquely identifies this application. Do not use the same AppId value in installers for other applications.
; (To generate a new GUID, click Tools | Generate GUID inside the IDE.)
AppId={{D4B26C38-8B90-44AA-89CF-5D2B3C6A2F1B}
AppName=Danbo
AppVersion={#MyAppVersion}
;AppVerName=Danbo 1.0.2
AppPublisher=Danbo Team
AppPublisherURL=https://github.com/yourusername/danbo
AppSupportURL=https://github.com/yourusername/danbo
AppUpdatesURL=https://github.com/yourusername/danbo
DefaultDirName={autopf}\Danbo
DisableProgramGroupPage=yes
; Remove the following line to run in administrative install mode (install for all users.)
PrivilegesRequired=lowest
OutputDir=..\..\installer
OutputBaseFilename=Danbo_Setup
SetupIconFile=..\..\windows\runner\resources\app_icon.ico
Compression=lzma
SolidCompression=yes
WizardStyle=modern

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

[Files]
Source: "..\..\build\windows\x64\runner\Release\danbo.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs
; NOTE: Don't use "Flags: ignoreversion" on any shared system files

[Icons]
Name: "{autoprograms}\Danbo"; Filename: "{app}\danbo.exe"
Name: "{autodesktop}\Danbo"; Filename: "{app}\danbo.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\danbo.exe"; Description: "{cm:LaunchProgram,Danbo}"; Flags: nowait postinstall skipifsilent
