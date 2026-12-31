#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
cat Sushi/{Artwork,Bailian,Book,Settlement,Report,Layout}.swift Checks/Scenarios.swift | xcrun swift -
