# Instalador online de Threat Analyzer

Estos scripts preparan una instalación local de Windows antes de construir el
instalador `.exe` con Inno Setup.

## Uso durante desarrollo

```powershell
Set-ExecutionPolicy -Scope Process Bypass
.\installer\install.ps1
.\installer\launch.ps1
```

`install.ps1` crea `.venv` e instala [requirements.txt](../requirements.txt).
`launch.ps1` inicia Ollama, descarga `llama3.2:1b` si es necesario y abre la
aplicación Streamlit.

## Dependencias externas

- Python 3.12; el script intenta descargarlo desde python.org si no está instalado.
- Ollama; debe instalarse desde https://ollama.com/download/windows si el script no lo encuentra.
- Npcap; es necesario para la captura de paquetes en Windows.

El CSV de entrenamiento y `train.py` no se ejecutan durante el arranque de la
aplicación. El instalador utiliza los artefactos ya guardados en `models/`.
