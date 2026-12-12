#!/bin/sh
# Fails if app code breaks the team's memory rules (ADR 001, leak check).
# Usage: scripts/check-memory-rules.sh [folder]   (default: MoodJournal)
#
# Rule: never `assign(to: \.property, on: self)`. It keeps a strong reference to self that
# [weak self] cannot break, so the screen leaks. Use `assign(to: &$property)` or
# `sink { [weak self] value in self?.property = value }` instead.
folder="${1:-MoodJournal}"
matches=$(grep -rnE 'assign\(to:[^)]*on:[[:space:]]*self[[:space:]]*\)' "$folder" --include='*.swift')
if [ -n "$matches" ]; then
    echo "$matches" | while IFS= read -r match; do
        echo "::error::assign(to:on: self) retains self strongly (ADR 001): $match"
    done
    exit 1
fi
echo "Memory rules OK: no assign(to:on: self) in $folder"
