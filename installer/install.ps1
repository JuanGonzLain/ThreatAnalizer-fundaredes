# Archivo: installer/install.ps1 — Prepara la instalación local de Threat Analyzer.
# Crea el entorno Python, instala requirements.txt y comprueba las dependencias
# externas que necesitará launch.ps1, principalmente Ollama y Npcap.

[CmdletBinding()]
param(
    [string]$AppRoot = (Split-Path -Parent $PSScriptRoot)
)

$ErrorActionPreference = "Stop"

$requirementsPath = Join-Path $AppRoot "requirements.txt"
$venvPath = Join-Path $AppRoot ".venv"
$pythonInstallerUrl = "https://www.python.org/ftp/python/3.12.3/python-3.12.3-amd64.exe"
$pythonInstallerPath = Join-Path $env:TEMP "ThreatAnalyzer-python-3.12.3.exe"

function Get-Python312 {
    $pythonLauncher = Get-Command py -ErrorAction SilentlyContinue

    if ($null -ne $pythonLauncher) {
        try {
            $pythonPath = & $pythonLauncher.Source -3.12 -c "import sys; print(sys.executable)"
            if ($LASTEXITCODE -eq 0 -and $pythonPath) {
                return $pythonPath.Trim()
            }
        }
        catch {
            # Se continúa con la búsqueda de una instalación alternativa.
        }
    }

    $knownPaths = @(
        (Join-Path $env:LocalAppData "Programs\Python\Python312\python.exe"),
        (Join-Path $env:ProgramFiles "Python312\python.exe")
    )

    foreach ($knownPath in $knownPaths) {
        if (Test-Path $knownPath) {
            return $knownPath
        }
    }

    return $null
}

if (-not (Test-Path $requirementsPath)) {
    throw "No se encontró requirements.txt en $AppRoot."
}

$python = Get-Python312

if (-not $python) {
    Write-Host "Python 3.12 no está instalado. Descargando el instalador oficial..."
    Invoke-WebRequest -Uri $pythonInstallerUrl -OutFile $pythonInstallerPath

    Start-Process -FilePath $pythonInstallerPath -Wait -ArgumentList @(
        "/quiet",
        "InstallAllUsers=0",
        "PrependPath=0",
        "Include_pip=1",
        "Include_test=0"
    )

    $python = Get-Python312
}

if (-not $python) {
    throw "No se pudo localizar Python 3.12 después de la instalación."
}

Write-Host "Python seleccionado: $python"

if (-not (Test-Path $venvPath)) {
    Write-Host "Creando entorno virtual..."
    & $python -m venv $venvPath
}

$venvPython = Join-Path $venvPath "Scripts\python.exe"

if (-not (Test-Path $venvPython)) {
    throw "No se pudo crear el entorno virtual en $venvPath."
}

Write-Host "Instalando dependencias Python..."
& $venvPython -m pip install --upgrade pip
& $venvPython -m pip install -r $requirementsPath

$ollama = Get-Command ollama -ErrorAction SilentlyContinue
if ($null -eq $ollama) {
    Write-Warning "Ollama no está instalado. Instálalo desde https://ollama.com/download/windows antes de ejecutar launch.ps1."
}
else {
    Write-Host "Ollama encontrado: $($ollama.Source)"
}

$npcapPath = Join-Path $env:windir "System32\Npcap"
if (-not (Test-Path $npcapPath)) {
    Write-Warning "No se detectó Npcap. La captura de paquetes necesitará Npcap instalado en Windows."
}

Write-Host "Instalación de dependencias completada."
Write-Host "Ejecuta installer\launch.ps1 para iniciar Threat Analyzer."
