# Publicação Android

Passos para sair do esboço até um pacote publicável. Valores marcados com
"conferir" mudam com o tempo: confirme na documentação do Flutter e do Play Console.

## 1. Identidade do app

- `applicationId`: `br.com.bimatec.contadorfacil` (D-08). **Não muda depois de publicar.**
  Confirmar P-05 (domínio da BIMA TEC) antes de fixar.
- Nome exibido: `Contador Fácil` (em `android/app/src/main/AndroidManifest.xml`, `android:label`).
- Versão: `version: 0.1.0+1` em `pubspec.yaml`; o número depois do `+` (versionCode)
  sobe a cada envio ao Play.

## 2. Manifesto e permissões

O app não precisa de nenhuma permissão perigosa. Mantenha o manifesto enxuto:

| Permissão | Quando | Por quê |
|-----------|--------|---------|
| `INTERNET` | só com anúncios/compra/consentimento | AdMob, Billing, UMP |
| `VIBRATE` | sim | vibração ao tocar (RF de feedback) |
| `WAKE_LOCK` | sim | tela ativa durante a contagem (`wakelock_plus`) |

Não adicione câmera, microfone, localização, contatos nem acesso amplo ao
armazenamento: a política de privacidade afirma que o app não os usa. CSV e
backup saem pelo seletor de compartilhamento do Android, sem permissão extra.

Os pacotes `share_plus`, `file_picker` e `wakelock_plus` podem acrescentar
entradas ao manifesto final. Depois da primeira compilação, confira o manifesto
mesclado (`android/app/build/intermediates/merged_manifests/`) e remova o que
não for necessário.

## 3. SDK mínimo e alvo

- `minSdk`: defina em `android/app/build.gradle(.kts)`; o padrão do Flutter serve
  para o MVP. Mais baixo = mais aparelhos, mais testes.
- `targetSdk`: conferir a exigência atual do Google Play para novos apps.

## 4. Assinatura

1. Gere uma chave de upload (uma vez, guarde em local seguro e com backup):

   ```bash
   keytool -genkey -v -keystore upload-keystore.jks -keyalg RSA \
     -keysize 2048 -validity 10000 -alias upload
   ```

2. Crie `android/key.properties` (**fora do Git**; o `.gitignore` já ignora
   esse arquivo e `*.jks`):

   ```
   storePassword=...
   keyPassword=...
   keyAlias=upload
   storeFile=/caminho/para/upload-keystore.jks
   ```

3. Faça o `build.gradle` ler esse arquivo no bloco `signingConfigs.release`
   (modelo na documentação oficial do Flutter, "Build and release an Android app").
4. Ative o **Play App Signing** no Play Console: o Google guarda a chave final e
   você mantém só a de upload.

## 5. Gerar o pacote

```bash
flutter build appbundle --release                    # sem anúncios (teste fechado inicial)
flutter build appbundle --release --dart-define=ADS_ENABLED=true   # só quando AdMob estiver pronto
```

O arquivo sai em `build/app/outputs/bundle/release/app-release.aab`.

## 6. Antes de enviar

- [ ] CI verde (aba Actions)
- [ ] `flutter analyze` e `flutter test` sem erros
- [ ] Teste manual do roteiro em `docs/teste-fechado.md`, seção "Interno"
- [ ] Política de privacidade revisada e publicada em URL pública (o Play exige o link)
- [ ] Ícone e telas de loja prontos (`docs/play-store.md`)
