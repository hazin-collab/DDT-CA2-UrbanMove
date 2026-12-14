#!/usr/bin/env bash

# UrbanMove Taxi Services
# Automated development environment checks

set -euo pipefail

# Locate the project root directory
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

cd "$PROJECT_ROOT"

# Use the project's Python virtual environment
PYTHON=".venv/Scripts/python.exe"

echo "========================================"
echo " UrbanMove - Automated Environment Check"
echo "========================================"

# Check that the virtual environment exists
if [[ ! -f "$PYTHON" ]]; then
    echo "ERROR: Python virtual environment not found." >&2
    exit 1
fi

echo "[1/3] Checking Python version..."
"$PYTHON" --version

echo "[2/3] Checking Python dependencies..."
"$PYTHON" -m pip check

echo "[3/3] Checking Ganache connection..."
"$PYTHON" scripts/check_connection.py

echo "========================================"
echo " All environment checks passed."
echo "========================================"