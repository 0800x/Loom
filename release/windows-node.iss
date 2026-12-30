[Setup]
AppId=LoomHomeNodeEasy
AppName=Loom Home Node
AppVersion={#ReleaseVersion}
DefaultDirName={localappdata}\Programs\LoomNode
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
OutputDir=..\dist
OutputBaseFilename=Loom-{#ReleaseVersion}-node-windows-x64-setup
Compression=lzma2
SolidCompression=yes
UninstallDisplayName=Loom Home Node
UninstallDisplayIcon={app}\LoomManager.exe
[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"
[InstallDelete]
Type: files; Name: "{userprograms}\Loom Home Node\Start server.lnk"
[Files]
Source: "{#BundleDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs
[Icons]
Name: "{userprograms}\Loom Home Node\Loom Manager"; Filename: "{app}\LoomManager.exe"; WorkingDir: "{app}"
Name: "{userdesktop}\Loom Home Node"; Filename: "{app}\LoomManager.exe"; WorkingDir: "{app}"; Tasks: desktopicon
Name: "{userprograms}\Loom Home Node\Renew certificate"; Filename: "{app}\LoomManager.exe"; Parameters: "--renew"; WorkingDir: "{app}"
[Run]
Filename: "{app}\LoomManager.exe"; WorkingDir: "{app}"; Flags: nowait postinstall skipifsilent
