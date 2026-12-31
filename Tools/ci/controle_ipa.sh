#!/bin/bash
# Contrôle une IPA non signée. Usage : controle_ipa.sh fichier.ipa KazFit|KazFitLite
set -euo pipefail
IPA="$1"; T=$(mktemp -d); unzip -q "$IPA" -d "$T"
A="$T/Payload/KazFit.app"; P="$A/Info.plist"
ko() { echo "ÉCHEC : $1"; exit 1; }
lire() { /usr/libexec/PlistBuddy -c "Print :$1" "$P" 2>/dev/null; }
[ -d "$A" ] || ko "Payload/KazFit.app absent"
B="$A/$(lire CFBundleExecutable)"
[ "$(lipo -archs "$B")" = arm64 ] || ko "binaire non arm64"
[ "$(lire CFBundleIdentifier)" = fr.jeho974.kazfit ] || ko "bundle ID"
[ -n "$(lire CFBundleShortVersionString)" ] || ko "version"
[ "$(lire CFBundleVersion)" -ge 1 ] || ko "numéro de build"
[ "$(lire MinimumOSVersion)" = 26.0 ] || ko "iOS minimum"
# iPhone seul, extension comprise : une seule famille d'appareils, la 1.
while IFS= read -r p; do
  [ "$(/usr/libexec/PlistBuddy -c "Print :UIDeviceFamily" "$p" | grep -E '[0-9]' | tr -d ' \n')" = 1 ] || ko "pas réservé à l’iPhone : ${p#"$T"/}"
done < <(find "$A" -name Info.plist \( -path "*.app/Info.plist" -o -path "*.appex/Info.plist" \))
[ -n "$(lire CFBundleIcons:CFBundlePrimaryIcon:CFBundleIconName)" ] && [ -f "$A/Assets.car" ] || ko "icône"
for c in NSLocationWhenInUseUsageDescription NSMotionUsageDescription NSBluetoothAlwaysUsageDescription NSCameraUsageDescription NSFaceIDUsageDescription; do
  [ -n "$(lire $c)" ] || ko "texte d’autorisation $c"
done
[ -z "$(find "$A" -name '*.mobileprovision')" ] || ko "profil de provisionnement présent"
[ -z "$(find "$A" -name '_CodeSignature')" ] || ko "signature présente"
[ -f "$A/PrivacyInfo.xcprivacy" ] || ko "manifeste de confidentialité"
if [ "$2" = KazFitLite ]; then
  [ ! -d "$A/PlugIns" ] || ko "extension présente dans la version Lite"
  ! otool -L "$B" | grep -q HealthKit || ko "HealthKit lié dans la version Lite"
else
  [ -f "$A/PlugIns/KazFitWidget.appex/Info.plist" ] || ko "extension absente"
  [ -n "$(lire NSHealthShareUsageDescription)" ] || ko "texte Apple Santé"
fi
echo "OK : $IPA, version $(lire CFBundleShortVersionString) ($(lire CFBundleVersion)), $(du -h "$IPA" | cut -f1)"
rm -rf "$T"
