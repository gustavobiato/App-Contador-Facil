#!/usr/bin/env bash
# Gera o pacote de release COM anúncios usando os IDs reais de ads.local.env
# (que não vai para o Git). Rode na raiz do projeto, com o Flutter instalado e a
# pasta android/ já gerada e com a assinatura configurada (docs/publicacao-android.md).
set -euo pipefail

env_file="${ADS_ENV_FILE:-ads.local.env}"
if [ ! -f "$env_file" ]; then
  echo "Faltou $env_file. Copie ads.local.env.example e preencha com os IDs do AdMob." >&2
  exit 1
fi
# shellcheck disable=SC1090
source "$env_file"

# Recusa IDs de teste do Google e o modelo não preenchido: o AdMob não paga anúncio de teste.
for v in "${ADMOB_APP_ID:-}" "${ADMOB_BANNER_ID:-}"; do
  case "$v" in
    ""|*3940256099942544*|*0000000000000000*)
      echo "ID inválido ou de teste: '$v'. Preencha os IDs reais em $env_file." >&2
      exit 1;;
  esac
done
case "$ADMOB_APP_ID" in *~*) ;; *) echo "ADMOB_APP_ID deve conter '~'." >&2; exit 1;; esac
case "$ADMOB_BANNER_ID" in */*) ;; *) echo "ADMOB_BANNER_ID deve conter '/'." >&2; exit 1;; esac

ADMOB_APP_ID="$ADMOB_APP_ID" "$(dirname "$0")/patch_android_manifest.sh"
flutter build appbundle --release \
  --dart-define=ADS_ENABLED=true \
  --dart-define=ADMOB_BANNER_ID="$ADMOB_BANNER_ID"
echo "Pronto: build/app/outputs/bundle/release/app-release.aab"
