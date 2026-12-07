# Instalador online de Threat Analyzer

Estos scripts preparan una instalación local de Windows antes de construir el
instalador `.exe` con Inno Setup.

El archivo [ThreatAnalyzer.iss](./ThreatAnalyzer.iss) es la plantilla del
instalador `.exe`. Inno Setup copia primero los archivos de la aplicación y
después ejecuta `install.ps1` para preparar las dependencias.

Los scripts también pueden ejecutarse directamente durante el desarrollo.

## Uso durante desarrollo

```powershell
Set-ExecutionPolicy -Scope Process Bypass
.\installer\install.ps1
.\installer\launch.ps1
```

`install.ps1` crea `.venv`, instala [requirements.txt](../requirements.txt),
instala Ollama mediante su script oficial y descarga `llama3.2:1b` desde
Internet. `launch.ps1` comprueba nuevamente Ollama y el modelo antes de abrir
la aplicación Streamlit.

## Compilación con Inno Setup

En Windows, abre `installer/ThreatAnalyzer.iss` con Inno Setup y selecciona
**Build > Compile**. El instalador resultante se guarda en `dist/` como
`ThreatAnalyzer-Setup.exe`.

El `.iss` incluye `app.py`, `src/`, `models/`, `requirements.txt` y los scripts
del instalador. No incluye `.venv/` ni `data/dataset/`; el entorno virtual y
las dependencias se crean en el equipo final durante `install.ps1`.

## Acciones de `install.ps1`

El script recibe opcionalmente la carpeta raíz mediante `-AppRoot`. Si no se
indica, usa la carpeta padre de `installer/`:

```text
AppRoot = carpeta raíz del proyecto
requirementsPath = AppRoot\requirements.txt
venvPath = AppRoot\.venv
```

### Dependencias que sí instala

1. **Python 3.12.3 para Windows de 64 bits**, únicamente si no encuentra
   Python 3.12. Lo descarga desde python.org y guarda temporalmente el
   instalador en:

   ```text
   %TEMP%\ThreatAnalyzer-python-3.12.3.exe
   ```

2. **pip**, incluido en la instalación de Python y actualizado dentro del
   entorno virtual.

3. **Paquetes Python del proyecto**, instalados mediante:

   ```powershell
   .venv\Scripts\python.exe -m pip install -r requirements.txt
   ```

   Entre los paquetes principales están Streamlit, Scapy, PyTorch, pandas,
   NumPy y requests. El archivo [requirements.txt](../requirements.txt)
   también contiene las dependencias transitivas con sus versiones fijadas.

4. **Ollama para Windows**, mediante el script oficial disponible en
   `https://ollama.com/install.ps1`, si el comando `ollama` no está disponible.
   Esta acción necesita conexión a Internet.

5. **Modelo `llama3.2:1b`**, mediante:

   ```powershell
   ollama pull llama3.2:1b
   ```

   El modelo se descarga únicamente si no aparece en `ollama list`.

El entorno virtual queda ubicado en:

```text
AppRoot\.venv
```

### Dependencias que instala de forma interactiva

- **Npcap:** comprueba la carpeta `C:\Windows\System32\Npcap` y el servicio
  `npcap`. Si no existe, descarga el instalador oficial y lo ejecuta para que
  el usuario confirme la instalación y los permisos del controlador de red.
  Después vuelve a comprobar que Npcap haya quedado instalado.

  La edición gratuita de Npcap no permite redistribuir el instalador dentro de
  un producto y no ofrece instalación silenciosa; la instalación silenciosa y
  la redistribución requieren Npcap OEM. Por eso `install.ps1` descarga Npcap
  desde el sitio oficial durante la instalación.

## Acciones de `launch.ps1`

Después de `install.ps1`, `launch.ps1`:

1. Busca Ollama.
2. Inicia `ollama serve` si el servicio no está respondiendo.
3. Comprueba si existe el modelo `llama3.2:1b`.
4. Ejecuta `ollama pull llama3.2:1b` si el modelo falta.
5. Define `OLLAMA_URL` como `http://localhost:11434/api/generate`.
6. Inicia Streamlit usando `AppRoot\.venv\Scripts\python.exe`.
7. Abre la aplicación en `http://localhost:8501`.

## Dependencias externas

- Python 3.12; el script intenta descargarlo desde python.org si no está instalado.
- Ollama; `install.ps1` intenta instalarlo mediante su script oficial y necesita Internet.
- Npcap; es necesario para la captura de paquetes en Windows. `install.ps1`
  lo descarga e instala de forma interactiva si no está presente.

El CSV de entrenamiento y `train.py` no se ejecutan durante el arranque de la
aplicación. El instalador utiliza los artefactos ya guardados en `models/`.
