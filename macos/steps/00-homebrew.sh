#!/usr/bin/env bash
set -euo pipefail

echo "==> Checking for Homebrew"

if ! command -v brew >/dev/null 2>&1; then
  echo "Homebrew isn't installed. Install it from https://brew.sh, then rerun this setup." >&2
  exit 1
fi

brew update
echo "00-homebrew complete"
