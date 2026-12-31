#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
cat Sushi/{Artwork,Book,Settlement,Report,Layout}.swift Checks/Scenarios.swift | xcrun swift -D DEBUG -
for mode in debug release; do
  if [[ "$mode" == debug ]]; then
    cat Sushi/Book.swift Checks/Environment.swift | xcrun swift -D DEBUG -
  else
    cat Sushi/Book.swift Checks/Environment.swift | xcrun swift -
  fi
done
