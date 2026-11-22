; Instalador de CinemaLove para Windows (Inno Setup 6). Lo invoca scripts\dist-win.ps1, que pasa:
;   /DAppVersion=<versión>  /DSourceDir=<dist\CinemaLove-win>  /DOutDir=<dist>
; Instala por usuario (sin administrador) en %LOCALAPPDATA%\Programs\CinemaLove; el asistente permite elegir «para todos los usuarios».
; Los datos del usuario (cinemalove.sqlite, images\, config.yaml, window.ini) NO viven en la carpeta de la app y NUNCA se borran al desinstalar.

#ifndef AppVersion
  #define AppVersion "0.0.0"
#endif
#ifndef SourceDir
  #error Falta /DSourceDir (carpeta dist\CinemaLove-win)
#endif
#ifndef OutDir
  #define OutDir "."
#endif

[Setup]
AppId={{6F0D5E1A-3B7C-4C52-9A4E-C1E7A2D0B8F3}
AppName=CinemaLove
AppVersion={#AppVersion}
AppVerName=CinemaLove {#AppVersion}
AppPublisher=CinemaLove
DefaultDirName={autopf}\CinemaLove
DefaultGroupName=CinemaLove
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
OutputDir={#OutDir}
OutputBaseFilename=CinemaLove-Setup-{#AppVersion}
Compression=lzma2/ultra64
SolidCompression=yes
WizardStyle=modern
UninstallDisplayName=CinemaLove
UninstallDisplayIcon={app}\cinemalove.exe
CloseApplications=yes
RestartApplications=no
InfoBeforeFile={#SourceDir}\licencias\LEEME.txt

[Languages]
Name: "spanish"; MessagesFile: "compiler:Languages\Spanish.isl"

[Tasks]
Name: "desktopicon"; Description: "Crear un acceso directo en el &escritorio"; GroupDescription: "Accesos directos:"; Flags: unchecked

[Files]
Source: "{#SourceDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\CinemaLove"; Filename: "{app}\cinemalove.exe"; WorkingDir: "{app}"
Name: "{autodesktop}\CinemaLove"; Filename: "{app}\cinemalove.exe"; WorkingDir: "{app}"; Tasks: desktopicon

[Run]
Filename: "{app}\cinemalove.exe"; Description: "Abrir CinemaLove"; Flags: nowait postinstall skipifsilent
