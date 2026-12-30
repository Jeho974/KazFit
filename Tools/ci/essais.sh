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
# Vrai si toutes les erreurs viennent du simulateur et si KazFit n'a pas planté.
# Seuls les tests touchés sont alors relancés, une fois, et c'est écrit dans le journal.
# Perte de contact et requête expirée ne comptent comme pannes que pour les séries de captures.
panne() {
  local e motif="Failed to terminate fr\.jeho974\.kazfit"
  case "$SERIE" in unitaires) return 1;; clair|sombre|grand) motif="$motif|Lost connection to the application|Timed out while evaluating UI query";; esac
  e=$(grep -E "error: -\[" "build/logs/$SERIE.log")
  [ "$1" = 1 ] && [ -n "$e" ] || return 1
  echo "$e" | grep -qvE "$motif" && return 1
  REPRISE=()
  while read -r t; do REPRISE+=("-only-testing:$t"); done < <(echo "$e" | sed -E 's/.*-\[([A-Za-z0-9]+)\.([A-Za-z0-9]+) ([A-Za-z0-9_]+)\].*/\1\/\2\/\3/' | sort -u)
  echo "PANNE DU SIMULATEUR, tests relancés : ${REPRISE[*]}"
}
# Lance xcodebuild ; recommence une fois si le simulateur n'a démarré aucun test.
lancer() {
  local n debut
  for n in 1 2; do
    debut=$(date +%s)
    rm -rf "build/$SERIE.xcresult"
    xcodebuild test-without-building "${OPTIONS[@]}" "$@" 2>&1 | tee "build/logs/$SERIE.log" | grep --line-buffered -E "$FILTRE"
    CODE=${PIPESTATUS[0]}
    python3 Tools/ci/lenteurs.py etapes "build/logs/$SERIE.log"
    [ "$CODE" = 0 ] && return 0
    sleep 5 # le rapport de plantage est écrit avec un léger retard
    python3 Tools/ci/plantages.py "$debut" || return "$CODE"
    if grep -qE "Test [Cc]ase .*(passed|failed)|✔|✘" "build/logs/$SERIE.log"; then panne "$n" || return "$CODE"; set -- "${REPRISE[@]}"; continue; fi
    echo "Aucun test lancé :"; tail -25 "build/logs/$SERIE.log"
    xcrun simctl shutdown "$U"; xcrun simctl boot "$U"; xcrun simctl bootstatus "$U" -b > /dev/null
  done
  return "$CODE"
}
# SONDE=1 : relève ce que fait le fil principal de l'app. Elle charge la machine, donc seulement pour chercher un blocage.
if [ "${SONDE:-}" = 1 ]; then
  python3 Tools/ci/lenteurs.py surveiller & VEILLE=$!
  trap 'kill "$VEILLE" 2> /dev/null' EXIT
fi
case "$SERIE" in
  unitaires) lancer -only-testing:KazFitTests ;;
  parcours)
    lancer -only-testing:KazFitUITests/ParcoursTests -test-timeouts-enabled YES -default-test-execution-time-allowance 900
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
    # Un test à la fois : ses captures sont dans le journal même si la suite dépasse le temps permis.
    ECHEC=0
    for T in $(grep -oE "func test[A-Za-z0-9]+" UITests/CapturesTests.swift | cut -c6-); do
      lancer "-only-testing:KazFitUITests/CapturesTests/$T" || ECHEC=$?
      python3 Tools/ci/captures.py "build/$SERIE.xcresult" "build/captures/$SERIE" || ECHEC=1
    done
    exit $ECHEC ;;
esac
