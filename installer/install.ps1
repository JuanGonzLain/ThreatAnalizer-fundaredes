# Archivo: installer/install.ps1 — Prepara la instalación local de Threat Analyzer.
# Crea el entorno Python, instala requirements.txt y comprueba las dependencias
# externas que necesitará launch.ps1, principalmente Ollama y Npcap. También
# instala Ollama y descarga el modelo configurado cuando no están disponibles.

[CmdletBinding()]
param(
    # Carpeta raíz de la aplicación. Por defecto es la carpeta padre de
    # installer/, es decir, la carpeta que contiene app.py y requirements.txt.
    [string]$AppRoot = (Split-Path -Parent $PSScriptRoot)
)

# Hace que los errores detengan el script en lugar de continuar con una
# instalación incompleta.
$ErrorActionPreference = "Stop"

# Ruta del archivo que declara las dependencias Python del proyecto.
$requirementsPath = Join-Path $AppRoot "requirements.txt"

# Ruta donde se crea el entorno virtual local de la aplicación.
$venvPath = Join-Path $AppRoot ".venv"

# URL y ruta temporal del instalador oficial de Python 3.12.3 para Windows
# de 64 bits. Solo se utilizan si Python 3.12 no está disponible.
$pythonInstallerUrl = "https://www.python.org/ftp/python/3.12.3/python-3.12.3-amd64.exe"
$pythonInstallerPath = Join-Path $env:TEMP "ThreatAnalyzer-python-3.12.3.exe"

# URL del instalador oficial de Ollama para Windows. Ollama publica este script
# para instalar su aplicación y el comando ollama en el equipo del usuario.
$ollamaInstallScriptUrl = "https://ollama.com/install.ps1"
$modelName = "llama3.2:1b"
$ollamaUrl = "http://localhost:11434"
$ollamaApiUrl = "$ollamaUrl/api/tags"

# URL y ruta temporal del instalador oficial de Npcap. La edición gratuita se
# ejecuta de forma interactiva; la instalación silenciosa requiere Npcap OEM.
$npcapInstallerUrl = "https://npcap.com/dist/npcap-1.90.exe"
$npcapInstallerPath = Join-Path $env:TEMP "ThreatAnalyzer-npcap-1.90.exe"
$npcapPath = Join-Path $env:windir "System32\Npcap"

function Get-Python312 { #funcion para localizar Python 3.12 en el sistema, ya sea mediante el Python Launcher o rutas conocidas de instalación.
    # Busca primero el Python Launcher de Windows (py) y solicita una versión
    # 3.12 concreta para no depender de la versión predeterminada del sistema.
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

    # Rutas habituales de una instalación de Python 3.12 por usuario o para
    # todos los usuarios. Estas rutas se revisan si no existe el comando py.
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

function Get-OllamaPath { #funcion para localizar el comando de Ollama en el sistema, ya sea mediante el PATH o rutas conocidas de instalación.
    # Busca Ollama en el PATH y en las rutas habituales de instalación por
    # usuario o para todos los usuarios.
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
    # Consulta la API local para saber si el servidor de Ollama está disponible.
    try {
        Invoke-WebRequest -Uri $ollamaApiUrl -UseBasicParsing -TimeoutSec 3 | Out-Null
        return $true
    }
    catch {
        return $false
    }
}

function Test-NpcapInstalled {
    # Comprueba tanto la carpeta habitual como el servicio del controlador.
    $npcapService = Get-Service -Name "npcap" -ErrorAction SilentlyContinue
    return (($null -ne $npcapService) -or (Test-Path $npcapPath))
}

# Verifica que el archivo de dependencias esté presente antes de modificar el
# entorno del usuario. El archivo se espera en la raíz del proyecto.
if (-not (Test-Path $requirementsPath)) {
    throw "No se encontró requirements.txt en $AppRoot."
}

$python = Get-Python312

if (-not $python) {
    # Descarga Python únicamente cuando no se encuentra una instalación válida.
    Write-Host "Python 3.12 no está instalado. Descargando el instalador oficial..."
    Invoke-WebRequest -Uri $pythonInstallerUrl -OutFile $pythonInstallerPath

    # Instala Python de forma silenciosa para el usuario actual, incluyendo
    # pip. No modifica el PATH del sistema porque se usará la ruta encontrada.
    Start-Process -FilePath $pythonInstallerPath -Wait -ArgumentList @(
        "/quiet",
        "InstallAllUsers=0",
        "PrependPath=0",
        "Include_pip=1",
        "Include_test=0"
    )

    $python = Get-Python312
}

# Detiene la instalación si Python sigue sin estar disponible después de la
# búsqueda o descarga.
if (-not $python) {
    throw "No se pudo localizar Python 3.12 después de la instalación."
}

Write-Host "Python seleccionado: $python"

if (-not (Test-Path $venvPath)) {
    # Crea un entorno aislado dentro de .venv para que las dependencias del
    # proyecto no se mezclen con otros paquetes Python del usuario.
    Write-Host "Creando entorno virtual..."
    & $python -m venv $venvPath
}

$venvPython = Join-Path $venvPath "Scripts\python.exe"

# Confirma que el ejecutable de Python del entorno virtual fue creado.
if (-not (Test-Path $venvPython)) {
    throw "No se pudo crear el entorno virtual en $venvPath."
}

# Actualiza pip dentro del entorno virtual y luego instala todas las versiones
# declaradas en requirements.txt. Aquí se instalan Streamlit, Scapy, PyTorch,
# pandas, NumPy, requests y las dependencias transitivas fijadas en ese archivo.
Write-Host "Instalando dependencias Python..."
& $venvPython -m pip install --upgrade pip
& $venvPython -m pip install -r $requirementsPath

# Comprueba si el comando de Ollama existe. Este script no instala Ollama;
# launch.ps1 lo necesita para iniciar el servicio y descargar el modelo.
$ollama = Get-OllamaPath
if ($null -eq $ollama) {
    # Instala Ollama ejecutando el script oficial descargado desde ollama.com.
    # Esta operación requiere conexión a Internet y puede mostrar solicitudes
    # de permisos propias del instalador de Ollama.
    Write-Host "Ollama no está instalado. Descargando el instalador oficial..."
    $ollamaInstallResponse = Invoke-WebRequest -Uri $ollamaInstallScriptUrl -UseBasicParsing

    # Windows PowerShell puede entregar Content como Byte[]. Se convierte a
    # texto UTF-8 antes de pasarlo a Invoke-Expression.
    if ($ollamaInstallResponse.Content -is [byte[]]) {
        $ollamaInstallContent = [System.Text.Encoding]::UTF8.GetString(
            $ollamaInstallResponse.Content
        )
    }
    else {
        $ollamaInstallContent = [string]$ollamaInstallResponse.Content
    }

    Invoke-Expression $ollamaInstallContent
    $ollama = Get-OllamaPath
}

if ($null -eq $ollama) {
    throw "No se pudo localizar Ollama después de la instalación."
}

Write-Host "Ollama seleccionado: $ollama"

if (-not (Test-OllamaRunning)) {
    # Inicia el servidor local si el instalador de Ollama no lo dejó activo.
    Write-Host "Iniciando el servidor de Ollama..."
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

# Descarga el modelo que utiliza llm.py. El comando es idempotente: si el
# modelo ya está instalado, Ollama no vuelve a descargarlo completo.
Write-Host "Comprobando el modelo $modelName..."
$installedModels = & $ollama list 2>$null
if (-not ($installedModels | Select-String -SimpleMatch $modelName)) {
    Write-Host "Descargando $modelName. Esta operación puede tardar..."
    & $ollama pull $modelName

    if ($LASTEXITCODE -ne 0) {
        throw "No se pudo descargar el modelo $modelName."
    }
}

# Comprueba Npcap antes de terminar. Si no está instalado, descarga el
# instalador oficial y lo ejecuta de forma interactiva para que el usuario
# confirme las opciones y los permisos del controlador de red.
if (-not (Test-NpcapInstalled)) {
    Write-Host "Npcap no está instalado. Descargando el instalador oficial..."
    Invoke-WebRequest -Uri $npcapInstallerUrl -OutFile $npcapInstallerPath

    Start-Process -FilePath $npcapInstallerPath -Wait

    if (-not (Test-NpcapInstalled)) {
        throw "Npcap no quedó instalado. La captura de paquetes no puede continuar."
    }
}

# La preparación terminó. El siguiente paso es ejecutar launch.ps1.
Write-Host "Instalación de dependencias completada."
Write-Host "Ejecuta installer\launch.ps1 para iniciar Threat Analyzer."
