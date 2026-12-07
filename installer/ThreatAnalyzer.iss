; Instalador de Threat Analyzer para Windows.
; Compilar con Inno Setup desde un equipo Windows.
; No incluye .venv ni data/dataset: se generan o se omiten durante la instalación.

#define MyAppName "Threat Analyzer"
#define MyAppVersion "1.0.0"
#define MyAppPublisher "Threat Analyzer"

[Setup]
AppId={{B4A6D4F5-5F9D-4C28-9B5C-9F0C7A2D83E1}
AppName={#MyAppName}
AppVersion={#MyAppVersion}
AppPublisher={#MyAppPublisher}
DefaultDirName={localappdata}\Programs\ThreatAnalyzer
DefaultGroupName={#MyAppName}
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
OutputDir=..\dist
OutputBaseFilename=ThreatAnalyzer-Setup
Compression=lzma
SolidCompression=yes
WizardStyle=modern
ArchitecturesInstallIn64BitMode=x64

[Files]
; Punto de entrada de Streamlit.
Source: "..\app.py"; DestDir: "{app}"; Flags: ignoreversion

; Dependencias Python declaradas por el proyecto.
Source: "..\requirements.txt"; DestDir: "{app}"; Flags: ignoreversion

; Código fuente de captura, análisis, ML e interpretación.
Source: "..\src\*"; DestDir: "{app}\src"; Flags: ignoreversion recursesubdirs createallsubdirs

; Artefactos entrenados usados por predict.py.
Source: "..\models\*"; DestDir: "{app}\models"; Flags: ignoreversion recursesubdirs createallsubdirs

; Scripts de instalación y lanzamiento.
Source: "..\installer\install.ps1"; DestDir: "{app}\installer"; Flags: ignoreversion
Source: "..\installer\launch.ps1"; DestDir: "{app}\installer"; Flags: ignoreversion

; Documentación.
Source: "..\README.md"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\installer\README.md"; DestDir: "{app}\installer"; Flags: ignoreversion

[Icons]
; Acceso directo del menú Inicio.
Name: "{autoprograms}\{#MyAppName}"; Filename: "powershell.exe"; Parameters: "-NoProfile -ExecutionPolicy Bypass -File ""{app}\installer\launch.ps1"" -AppRoot ""{app}"""; WorkingDir: "{app}"; IconFilename: "{sys}\shell32.dll"; IconIndex: 167

; Acceso directo opcional en el escritorio.
Name: "{autodesktop}\{#MyAppName}"; Filename: "powershell.exe"; Parameters: "-NoProfile -ExecutionPolicy Bypass -File ""{app}\installer\launch.ps1"" -AppRoot ""{app}"""; WorkingDir: "{app}"; IconFilename: "{sys}\shell32.dll"; IconIndex: 167

[Run]
; Se ejecuta después de copiar los archivos. Prepara Python, las dependencias,
; Ollama, el modelo y Npcap mediante install.ps1.
Filename: "powershell.exe"; Parameters: "-NoProfile -ExecutionPolicy Bypass -File ""{app}\installer\install.ps1"" -AppRoot ""{app}"""; WorkingDir: "{app}"; Flags: waituntilterminated; StatusMsg: "Instalando dependencias de Threat Analyzer..."

[UninstallDelete]
; .venv es generado por install.ps1 y no lo elimina automáticamente Inno Setup.
Type: filesandordirs; Name: "{app}\.venv"
