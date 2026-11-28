#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/src"
../.venv/bin/python -m retail_pipeline.main
