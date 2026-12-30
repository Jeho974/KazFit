#!/bin/bash
# Lance swift sous Linux dans l'image officielle. Exemple : Tools/swift.sh test
cd "$(dirname "$0")/.."
exec docker run --rm -v "$PWD":/src -v kazfit-build:/src/Packages/KazFitCore/.build -w /src/Packages/KazFitCore swift:6.2-noble swift "$@"
