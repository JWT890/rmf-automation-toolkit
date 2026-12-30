#!/bin/bash
# Start the Sentinel RMF Operations Dashboard
# Creates a local venv on first run and installs requirements.
cd "$(dirname "$0")"

if [ ! -d .venv ]; then
    echo "Creating virtual environment..."
    python3 -m venv .venv || { echo "Failed to create venv"; exit 1; }
    .venv/bin/python -m pip install --quiet --upgrade pip
    .venv/bin/python -m pip install --quiet -r requirements.txt
fi

.venv/bin/python app.py
