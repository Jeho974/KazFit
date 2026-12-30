#!/bin/bash
# Contrôle rapide de tous les types sur macOS, sans simulateur ni projet Xcode : app, Lite, widget et tests.
# Montre toutes les erreurs d'un coup, là où xcodebuild s'arrête à la première étape en échec.
set -uo pipefail
cd "$(dirname "$0")/../.."
SDK=$(xcrun --sdk iphonesimulator --show-sdk-path); PLAT=$(xcrun --sdk iphonesimulator --show-sdk-platform-path)
CHAINE=$(dirname "$(dirname "$(xcrun -f swiftc)")")
T=$(mktemp -d); CIBLE="$(uname -m)-apple-ios26.0-simulator"
BASE=(-sdk "$SDK" -target "$CIBLE" -swift-version 6 -I "$T" -module-cache-path "$T/cache")
ISOL=(-default-isolation MainActor -enable-upcoming-feature InferIsolatedConformances -enable-upcoming-feature NonisolatedNonsendingByDefault)
lister() { find "$@" -name "*.swift"; }
ECHEC=0
# Affiche les erreurs sans doublon.
controler() {
  local nom="$1"; shift
  if xcrun swiftc "$@" > "$T/journal" 2>&1; then echo "OK : $nom"; else
    echo "ÉCHEC : $nom"; grep -E "error:" "$T/journal" | sed "s|$PWD/||" | sort -u | head -150 || true
    grep -q "error:" "$T/journal" || tail -20 "$T/journal"; ECHEC=1
  fi
}
echo 'import Foundation
extension Bundle { static let module = Bundle.main }' > "$T/ressources.swift"
controler "moteur" "${BASE[@]}" -parse-as-library -emit-module -module-name KazFitCore -emit-module-path "$T/KazFitCore.swiftmodule" $(lister Packages/KazFitCore/Sources) "$T/ressources.swift"
APP=(-parse-as-library -module-name KazFit "${ISOL[@]}")
SRC=$(lister App/Sources DesignSystem Extensions/Shared)
controler "app" "${BASE[@]}" "${APP[@]}" -D DEBUG -typecheck $SRC
controler "app, réglage Release" "${BASE[@]}" "${APP[@]}" -typecheck $SRC
controler "app Lite" "${BASE[@]}" "${APP[@]}" -D LITE -typecheck $SRC
controler "widget" "${BASE[@]}" -parse-as-library -module-name KazFitWidget "${ISOL[@]}" -typecheck $(lister Extensions) DesignSystem/Tokens.swift
if [ $ECHEC = 0 ]; then
  FW=(-F "$PLAT/Developer/Library/Frameworks" -I "$PLAT/Developer/usr/lib" -plugin-path "$CHAINE/lib/swift/host/plugins/testing")
  controler "module de l'app" "${BASE[@]}" "${APP[@]}" -D DEBUG -enable-testing -emit-module -emit-module-path "$T/KazFit.swiftmodule" $SRC
  controler "tests" "${BASE[@]}" "${FW[@]}" -parse-as-library -module-name KazFitTests "${ISOL[@]}" -typecheck $(lister Tests)
  controler "tests d'interface" "${BASE[@]}" "${FW[@]}" -parse-as-library -module-name KazFitUITests -typecheck $(lister UITests)
fi
rm -rf "$T"
exit $ECHEC
