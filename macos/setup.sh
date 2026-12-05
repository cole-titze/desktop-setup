#!/usr/bin/env bash
# macOS ships bash 3.2: no mapfile, so steps are read with a while loop.
set -euo pipefail

AUTO=false
if [[ "${1:-}" == "-y" ]]; then
  AUTO=true
fi

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
STEPS_DIR="$ROOT_DIR/steps"

if [[ ! -d "$STEPS_DIR" ]]; then
  echo "ERROR: steps directory not found at: $STEPS_DIR" >&2
  exit 1
fi

echo "==> Running macOS setup from: $ROOT_DIR"
echo "==> Steps directory: $STEPS_DIR"
echo

STEPS=()
while IFS= read -r step; do
  STEPS+=("$step")
done < <(find "$STEPS_DIR" -maxdepth 1 -name '*.sh' | sort)

if [[ "${#STEPS[@]}" -eq 0 ]]; then
  echo "ERROR: No step scripts found in $STEPS_DIR" >&2
  exit 1
fi

for step in "${STEPS[@]}"; do
  echo "==> Running: $(basename "$step")"
  bash "$step"

  echo
  if [[ "$AUTO" == false ]]; then
    read -rp "Press Enter to continue to the next step..."
    echo
  fi
done

echo "All steps completed."
