# Archivo: installer/launch.ps1 — Inicia Ollama y Threat Analyzer en Windows.
# Usa el entorno creado por install.ps1, garantiza que el modelo local exista
# y ejecuta app.py con OLLAMA_URL apuntando al servicio local.

[CmdletBinding()]
param(
    # Carpeta raíz de la aplicación. Por defecto es la carpeta padre de
    # installer/, donde están app.py, src/ y el entorno virtual.
    [string]$AppRoot = (Split-Path -Parent $PSScriptRoot)
)

# Detiene el script ante errores para no abrir la aplicación sin sus servicios.
$ErrorActionPreference = "Stop"

# Identidad del modelo, dirección de Ollama y ejecutable Python que utilizará
# Streamlit. Estas rutas deben coincidir con install.ps1 y src/llm.py.
$modelName = "llama3.2:1b"
$ollamaUrl = "http://localhost:11434"
$ollamaApiUrl = "$ollamaUrl/api/tags"
$venvPython = Join-Path $AppRoot ".venv\Scripts\python.exe"

function Get-OllamaPath {
    # Busca el ejecutable de Ollama en el PATH y en sus rutas habituales de
    # instalación por usuario o para todos los usuarios.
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
    # Consulta la API local para confirmar que el servidor está disponible.
    # No basta con que ollama.exe exista: el servicio debe responder.
    try {
        Invoke-WebRequest -Uri $ollamaApiUrl -UseBasicParsing -TimeoutSec 3 | Out-Null
        return $true
    }
    catch {
        return $false
    }
}

# Comprueba que install.ps1 haya creado el entorno antes de iniciar la app.
if (-not (Test-Path $venvPython)) {
    throw "No se encontró el entorno Python. Ejecuta primero installer\install.ps1."
}

# Localiza Ollama. La instalación se realiza previamente mediante install.ps1;
# launch.ps1 solo inicia el servicio y usa el modelo ya preparado.
$ollama = Get-OllamaPath
if (-not $ollama) {
    throw "Ollama no está instalado. Ejecuta installer\install.ps1 y sigue las instrucciones de instalación."
}

if (-not (Test-OllamaRunning)) {
    # Inicia el servidor local de Ollama si no está activo. Start-Process no
    # bloquea esta consola; el bucle siguiente espera a que la API responda.
    Write-Host "Iniciando Ollama..."
    Start-Process -FilePath $ollama -ArgumentList "serve" -WindowStyle Hidden

    # Espera como máximo 30 segundos para que Ollama inicialice su API.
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

# install.ps1 normalmente ya descargó el modelo, pero esta comprobación hace
# que launch.ps1 también pueda recuperarlo si fue eliminado posteriormente.
Write-Host "Comprobando el modelo $modelName..."
$installedModels = & $ollama list 2>$null
if (-not ($installedModels | Select-String -SimpleMatch $modelName)) {
    # La descarga requiere Internet y puede tardar varios minutos.
    Write-Host "Descargando $modelName. Esta operación puede tardar..."
    & $ollama pull $modelName

    if ($LASTEXITCODE -ne 0) {
        throw "No se pudo descargar el modelo $modelName."
    }
}

# Esta variable se hereda al proceso hijo de Streamlit y permite que llm.py
# encuentre la API local de Ollama sin tener una dirección fija en el lanzador.
$env:OLLAMA_URL = "$ollamaUrl/api/generate"

# Los paths relativos de app.py, src/ y models/ deben resolverse desde la raíz
# del proyecto, no desde la carpeta desde la que se llamó este script.
Set-Location $AppRoot

# Ejecuta Streamlit usando exclusivamente el Python del entorno virtual.
Write-Host "Iniciando Streamlit..."
Start-Process -FilePath $venvPython -ArgumentList @(
    "-m",
    "streamlit",
    "run",
    "app.py",
    "--server.headless",
    "true"
) -WorkingDirectory $AppRoot

# Da tiempo a Streamlit para abrir el puerto antes de lanzar el navegador.
Start-Sleep -Seconds 3
Start-Process "http://localhost:8501"
