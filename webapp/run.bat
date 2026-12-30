@echo off
:: Start the Sentinel RMF Operations Dashboard
:: Creates a local venv on first run and installs requirements.
cd /d "%~dp0"

if not exist .venv (
    echo Creating virtual environment...
    python -m venv .venv
    if errorlevel 1 (
        echo Failed to create venv - is Python installed and on PATH?
        pause
        exit /b 1
    )
    .venv\Scripts\python.exe -m pip install --quiet --upgrade pip
    .venv\Scripts\python.exe -m pip install --quiet -r requirements.txt
)

.venv\Scripts\python.exe app.py
