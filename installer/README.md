# Threat Analyzer Online Installer

These scripts prepare a local Windows installation before building the `.exe`
installer with Inno Setup.

The [ThreatAnalyzer.iss](./ThreatAnalyzer.iss) file is the template for the
`.exe` installer. Inno Setup first copies the application files and then runs
`install.ps1` to prepare the dependencies.

The scripts can also be executed directly during development.

## Development usage

```powershell
Set-ExecutionPolicy -Scope Process Bypass
.\installer\install.ps1
.\installer\launch.ps1
```

`install.ps1` creates `.venv`, installs [requirements.txt](../requirements.txt),
installs Ollama using its official script, and downloads `llama3.2:1b` from the
Internet. `launch.ps1` checks Ollama and the model again before opening the
Streamlit application.

## Building with Inno Setup

On Windows, open `installer/ThreatAnalyzer.iss` with Inno Setup and select
**Build > Compile**. The resulting installer is saved in `dist/` as
`ThreatAnalyzer-Setup.exe`.

The `.iss` file includes `app.py`, `src/`, `models/`, `requirements.txt`, and
the installer scripts. It does not include `.venv/` or `data/dataset/`; the
virtual environment and dependencies are created on the target computer by
`install.ps1`.

## `install.ps1` actions

The script optionally receives the application root directory through
`-AppRoot`. If it is not provided, it uses the parent directory of
`installer/`:

```text
AppRoot = project root directory
requirementsPath = AppRoot\requirements.txt
venvPath = AppRoot\.venv
```

### Dependencies it installs

1. **Python 3.12.3 for 64-bit Windows**, only if Python 3.12 is not found. It
   downloads Python from python.org and temporarily stores the installer at:

   ```text
   %TEMP%\ThreatAnalyzer-python-3.12.3.exe
   ```

2. **pip**, included with the Python installation and updated inside the
   virtual environment.

3. **The project's Python packages**, installed with:

   ```powershell
   .venv\Scripts\python.exe -m pip install -r requirements.txt
   ```

   The main packages include Streamlit, Scapy, PyTorch, pandas, NumPy, and
   requests. [requirements.txt](../requirements.txt) also contains the
   transitive dependencies with their pinned versions.

4. **Ollama for Windows**, using the official script available at
   `https://ollama.com/install.ps1` if the `ollama` command is not available.
   This action requires an Internet connection.

5. **The `llama3.2:1b` model**, using:

   ```powershell
   ollama pull llama3.2:1b
   ```

   The model is downloaded only if it does not appear in `ollama list`.

The virtual environment is created at:

```text
AppRoot\.venv
```

### Dependencies installed interactively

- **Npcap:** the script checks the `C:\Windows\System32\Npcap` directory and
  the `npcap` service. If neither is found, it downloads the official
  installer and runs it so the user can confirm the installation and network
  driver permissions. It then checks that Npcap was installed successfully.

  The free edition of Npcap does not allow the installer to be redistributed
  inside a product and does not provide silent installation. Silent
  installation and redistribution require Npcap OEM. Therefore,
  `install.ps1` downloads Npcap from the official website during installation.

## `launch.ps1` actions

After `install.ps1`, `launch.ps1`:

1. Looks for Ollama.
2. Starts `ollama serve` if the service is not responding.
3. Checks whether the `llama3.2:1b` model exists.
4. Runs `ollama pull llama3.2:1b` if the model is missing.
5. Sets `OLLAMA_URL` to `http://localhost:11434/api/generate`.
6. Starts Streamlit using `AppRoot\.venv\Scripts\python.exe`.
7. Opens the application at `http://localhost:8501`.

## External dependencies

- Python 3.12; the script attempts to download it from python.org if it is not
  installed.
- Ollama; `install.ps1` attempts to install it using its official script and
  requires an Internet connection.
- Npcap; it is required for packet capture on Windows. `install.ps1` downloads
  and installs it interactively if it is not present.

The training CSV and `train.py` are not run when the application starts. The
installer uses the artifacts already stored in `models/`.
