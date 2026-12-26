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
[Files]
Source: "{#BundleDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs
[Icons]
Name: "{userprograms}\Loom Home Node\Loom Manager"; Filename: "{app}\LoomManager.exe"; WorkingDir: "{app}"
Name: "{userprograms}\Loom Home Node\Start server"; Filename: "{app}\node.exe"; Parameters: "--experimental-strip-types ""{app}\easy.mjs"""; WorkingDir: "{app}"
Name: "{userprograms}\Loom Home Node\Renew certificate"; Filename: "{app}\node.exe"; Parameters: "--experimental-strip-types ""{app}\easy.mjs"" --renew"; WorkingDir: "{app}"
[Run]
Filename: "{app}\LoomManager.exe"; WorkingDir: "{app}"; Flags: nowait postinstall skipifsilent
