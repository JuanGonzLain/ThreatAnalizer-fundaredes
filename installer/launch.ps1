# Archivo: installer/launch.ps1 — Inicia Ollama y Threat Analyzer en Windows.
# Usa el entorno creado por install.ps1, garantiza que el modelo local exista
# y ejecuta app.py con OLLAMA_URL apuntando al servicio local.

[CmdletBinding()]
param(
    [string]$AppRoot = (Split-Path -Parent $PSScriptRoot)
)

$ErrorActionPreference = "Stop"

$modelName = "llama3.2:1b"
$ollamaUrl = "http://localhost:11434"
$ollamaApiUrl = "$ollamaUrl/api/tags"
$venvPython = Join-Path $AppRoot ".venv\Scripts\python.exe"

function Get-OllamaPath {
    $ollamaCommand = Get-Command ollama -ErrorAction SilentlyContinue
    if ($null -ne $ollamaCommand) {
        return $ollamaCommand.Source
    }

    $knownPaths = @(
        (Join-Path $env:LocalAppData "Programs\Ollama\ollama.exe"),
        (Join-Path $env:ProgramFiles "Ollama\ollama.exe")
    )

    foreach ($knownPath in $knownPaths) {
        if (Test-Path $knownPath) {
            return $knownPath
        }
    }

    return $null
}

function Test-OllamaRunning {
    try {
        Invoke-WebRequest -Uri $ollamaApiUrl -UseBasicParsing -TimeoutSec 3 | Out-Null
        return $true
    }
    catch {
        return $false
    }
}

if (-not (Test-Path $venvPython)) {
    throw "No se encontró el entorno Python. Ejecuta primero installer\install.ps1."
}

$ollama = Get-OllamaPath
if (-not $ollama) {
    throw "Ollama no está instalado. Ejecuta installer\install.ps1 y sigue las instrucciones de instalación."
}

if (-not (Test-OllamaRunning)) {
    Write-Host "Iniciando Ollama..."
    Start-Process -FilePath $ollama -ArgumentList "serve" -WindowStyle Hidden

    $ollamaReady = $false
    for ($attempt = 0; $attempt -lt 30; $attempt++) {
        Start-Sleep -Seconds 1
        if (Test-OllamaRunning) {
            $ollamaReady = $true
            break
        }
    }

    if (-not $ollamaReady) {
        throw "Ollama no respondió en $ollamaUrl después de 30 segundos."
    }
}

Write-Host "Comprobando el modelo $modelName..."
$installedModels = & $ollama list 2>$null
if (-not ($installedModels | Select-String -SimpleMatch $modelName)) {
    Write-Host "Descargando $modelName. Esta operación puede tardar..."
    & $ollama pull $modelName
}

$env:OLLAMA_URL = "$ollamaUrl/api/generate"
Set-Location $AppRoot

Write-Host "Iniciando Streamlit..."
Start-Process -FilePath $venvPython -ArgumentList @(
    "-m",
    "streamlit",
    "run",
    "app.py",
    "--server.headless",
    "true"
) -WorkingDirectory $AppRoot

Start-Sleep -Seconds 3
Start-Process "http://localhost:8501"
