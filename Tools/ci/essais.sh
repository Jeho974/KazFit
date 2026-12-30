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
# Lance xcodebuild ; recommence une fois si le simulateur n'a démarré aucun test.
lancer() {
  local n
  for n in 1 2; do
    rm -rf "build/$SERIE.xcresult"
    xcodebuild test-without-building "${OPTIONS[@]}" "$@" 2>&1 | tee "build/logs/$SERIE.log" | grep --line-buffered -E "$FILTRE"
    CODE=${PIPESTATUS[0]}
    [ "$CODE" = 0 ] && return 0
    grep -qE "Test [Cc]ase .*(passed|failed)|✔|✘" "build/logs/$SERIE.log" && return "$CODE"
    echo "Aucun test lancé :"; tail -25 "build/logs/$SERIE.log"
    xcrun simctl shutdown "$U"; xcrun simctl boot "$U"; xcrun simctl bootstatus "$U" -b > /dev/null
  done
  return "$CODE"
}
case "$SERIE" in
  unitaires) lancer -only-testing:KazFitTests ;;
  parcours)
    lancer -only-testing:KazFitUITests/ParcoursTests -test-timeouts-enabled YES -default-test-execution-time-allowance 420
    ECHEC=$?
    [ $ECHEC = 0 ] || python3 Tools/ci/captures.py "build/$SERIE.xcresult" "build/captures/$SERIE"
    exit $ECHEC ;;
  clair|sombre|grand)
    LOOK=light; TAILLE=""
    [ "$SERIE" = sombre ] && LOOK=dark
    [ "$SERIE" = grand ] && TAILLE=UICTContentSizeCategoryAccessibilityL
    xcrun simctl status_bar "$U" override --time 09:41 --batteryState charged --batteryLevel 100 --cellularBars 4 --wifiBars 3
    xcrun simctl ui "$U" appearance "$LOOK"
    export TEST_RUNNER_TAILLE="$TAILLE"
    lancer -only-testing:KazFitUITests/CapturesTests
    ECHEC=$?
    python3 Tools/ci/captures.py "build/$SERIE.xcresult" "build/captures/$SERIE"
    exit $ECHEC ;;
esac
