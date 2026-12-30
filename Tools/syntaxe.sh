#!/bin/bash
# Contrôle la syntaxe de tout le code Swift de l'app sous Linux (pas les types).
cd "$(dirname "$0")/.."
exec docker run --rm -v "$PWD":/src -w /src swift:6.2-noble bash -c 'swiftc -frontend -parse $(find App DesignSystem Extensions Tests UITests -name "*.swift") && echo "syntaxe correcte"'
