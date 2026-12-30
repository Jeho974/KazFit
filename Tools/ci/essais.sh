#!/bin/bash
# Lance une série de tests sur des produits déjà compilés.
# Usage : essais.sh unitaires|parcours|clair|sombre|grand UDID
set -uo pipefail
cd "$(dirname "$0")/../.."
SERIE="$1"; U="$2"
mkdir -p build/logs
PLAN=$(find build/produits -name "*.xctestrun" | head -1)
OPTIONS=(-xctestrun "$PLAN" -destination "id=$U" -parallel-testing-enabled NO -resultBundlePath "build/$SERIE.xcresult")
xcrun simctl bootstatus "$U" -b > /dev/null
FILTRE='Test [Cc]ase.*(passed|failed)|✔|✘|↳|error:|Fatal|1 000 séances|\*\*'
case "$SERIE" in
  unitaires)
    xcodebuild test-without-building "${OPTIONS[@]}" -only-testing:KazFitTests 2>&1 | tee "build/logs/$SERIE.log" | grep --line-buffered -E "$FILTRE" ;;
  parcours)
    xcodebuild test-without-building "${OPTIONS[@]}" -only-testing:KazFitUITests/ParcoursTests -test-timeouts-enabled YES -default-test-execution-time-allowance 300 2>&1 \
      | tee "build/logs/$SERIE.log" | grep --line-buffered -E "$FILTRE" ;;
  clair|sombre|grand)
    LOOK=light; TAILLE=""
    [ "$SERIE" = sombre ] && LOOK=dark
    [ "$SERIE" = grand ] && TAILLE=UICTContentSizeCategoryAccessibilityL
    xcrun simctl status_bar "$U" override --time 09:41 --batteryState charged --batteryLevel 100 --cellularBars 4 --wifiBars 3
    xcrun simctl ui "$U" appearance "$LOOK"
    export TEST_RUNNER_TAILLE="$TAILLE"
    xcodebuild test-without-building "${OPTIONS[@]}" -only-testing:KazFitUITests/CapturesTests 2>&1 | tee "build/logs/$SERIE.log" | grep --line-buffered -E "$FILTRE"
    ECHEC=$?
    python3 Tools/ci/captures.py "build/$SERIE.xcresult" "build/captures/$SERIE"
    exit $ECHEC ;;
esac
