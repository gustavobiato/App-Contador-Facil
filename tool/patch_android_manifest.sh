#!/usr/bin/env bash
# Ajusta o AndroidManifest.xml gerado pelo `flutter create` para o AdMob:
#  - ID do aplicativo AdMob (meta-data obrigatório, senão o app fecha ao abrir);
#  - permissão INTERNET (anúncios, compra e consentimento).
#
# Uso:  tool/patch_android_manifest.sh
# O padrão é o ID de TESTE do Google. Para publicar, rode com o seu ID (que não
# vai para o Git):  ADMOB_APP_ID=ca-app-pub-XXXX~YYYY tool/patch_android_manifest.sh
set -euo pipefail

manifest="${MANIFEST:-android/app/src/main/AndroidManifest.xml}"
app_id="${ADMOB_APP_ID:-ca-app-pub-3940256099942544~3347511713}"

if [ ! -f "$manifest" ]; then
  echo "Manifesto não encontrado: $manifest" >&2
  exit 1
fi

if grep -q 'com.google.android.gms.ads.APPLICATION_ID' "$manifest"; then
  sed -i -E "s#(com\.google\.android\.gms\.ads\.APPLICATION_ID\"[[:space:]]*android:value=\")[^\"]*#\1${app_id}#" "$manifest"
else
  sed -i "s#</application>#    <meta-data android:name=\"com.google.android.gms.ads.APPLICATION_ID\" android:value=\"${app_id}\"/>\n    </application>#" "$manifest"
fi

if ! grep -q 'android.permission.INTERNET' "$manifest"; then
  sed -i "s#<application#    <uses-permission android:name=\"android.permission.INTERNET\"/>\n    <application#" "$manifest"
fi

echo "Manifesto ajustado (AdMob: ${app_id%%~*}~...)."
