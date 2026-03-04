#!/usr/bin/env bash
# run_with_prompt.sh – wrapper that asks for confirmation before executing a command
# Usage: ./run_with_prompt.sh <command> [args...]

cmd=("$@")

echo "⚠️ About to run:"
printf '  %q ' "${cmd[@]}"
echo

read -p "Proceed? (y/n): " -r ans
if [[ "$ans" =~ ^[Yy]([Ee][Ss])?$ ]]; then
  exec "${cmd[@]}"
else
  echo "⏹️ Execution cancelled by user."
  exit 1
fi
