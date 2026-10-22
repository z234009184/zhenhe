#ifndef MyAppVersion
  #define MyAppVersion "1.0.2"
#endif

[Setup]
; NOTE: The value of AppId uniquely identifies this application. Do not use the same AppId value in installers for other applications.
; (To generate a new GUID, click Tools | Generate GUID inside the IDE.)
AppId={{D4B26C38-8B90-44AA-89CF-5D2B3C6A2F1B}
AppName=帧盒文音
AppVersion={#MyAppVersion}
;AppVerName=帧盒文音 1.0.2
AppPublisher=Zhenhe Team
DefaultDirName={autopf}\帧盒文音
DisableProgramGroupPage=yes
; Remove the following line to run in administrative install mode (install for all users.)
PrivilegesRequired=lowest
OutputDir=..\..\installer
OutputBaseFilename=Zhenhe_Setup
SetupIconFile=..\..\windows\runner\resources\app_icon.ico
Compression=lzma
SolidCompression=yes
WizardStyle=modern

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

[Files]
Source: "..\..\build\windows\x64\runner\Release\zhenhe.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs
; NOTE: Don't use "Flags: ignoreversion" on any shared system files

[Icons]
Name: "{autoprograms}\帧盒文音"; Filename: "{app}\zhenhe.exe"
Name: "{autodesktop}\帧盒文音"; Filename: "{app}\zhenhe.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\zhenhe.exe"; Description: "{cm:LaunchProgram,帧盒文音}"; Flags: nowait postinstall skipifsilent
