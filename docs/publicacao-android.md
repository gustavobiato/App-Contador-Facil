# Publicação Android

Passos para sair do esboço até um pacote publicável. Valores marcados com
"conferir" mudam com o tempo: confirme na documentação do Flutter e do Play Console.

## 1. Identidade do app

- `applicationId`: `br.com.lgcbtec.contador_facil` (D-08, marca LGCBTec).
  **Não muda depois de publicar.** Confirmar P-05 antes do primeiro envio.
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
# com anúncios (só quando o app e o banner existirem no AdMob):
cp ads.local.env.example ads.local.env      # preencha com os IDs reais (fica fora do Git)
tool/build_release_ads.sh                   # recusa IDs de teste e gera o .aab
```

O arquivo sai em `build/app/outputs/bundle/release/app-release.aab`.

## 6. Antes de enviar

- [ ] CI verde (aba Actions)
- [ ] `flutter analyze` e `flutter test` sem erros
- [ ] Teste manual do roteiro em `docs/teste-fechado.md`, seção "Interno"
- [ ] Política de privacidade revisada e publicada em URL pública (o Play exige o link)
- [ ] Ícone e telas de loja prontos (`docs/play-store.md`)

## 7. Testar a compra Pro

O Billing só funciona com o app instalado a partir do Play (faixa de teste interno).

1. No Play Console, crie o produto in-app **não consumível** `contador_facil_pro_lifetime`
   (preço: P-06) e ative-o.
2. Em *Configurações → Teste de licença*, cadastre o e-mail Google de quem vai testar.
3. Envie um AAB de **release** para a faixa de teste interno e instale pelo link de teste.
   Release usa sempre a loja real (D-23). Num build de depuração o Pro é simulado, a não
   ser com `--dart-define=BILLING_ENABLED=true`.
4. Cenários: comprar, cancelar no diálogo, comprar de novo (já possui), desinstalar e
   reinstalar → "Restaurar compra", e (com cartão de teste lento) pagamento pendente.

## Anúncios (AdMob)

- O padrão do projeto usa os IDs de **teste** do Google, no manifesto e no Dart.
  Nunca publique com eles: o AdMob não paga anúncio de teste.
- Os IDs reais ficam só na sua máquina (variável de ambiente e `--dart-define`),
  não no Git. O `tool/patch_android_manifest.sh` troca o ID do app no manifesto
  e garante a permissão `INTERNET`.
- Sem `ADS_ENABLED=true` nenhum anúncio aparece e o formulário de consentimento
  não é mostrado. Com a versão Pro também não.
- Se o consentimento for exigido (UE, Reino Unido), o formulário aparece ao abrir
  o app e as Configurações ganham "Opções de privacidade dos anúncios".
- Antes de ligar: conferir na política de privacidade o trecho de anúncio
  marcado com `[CONFIRMAR]` e declarar o ID de publicidade na seção "Segurança
  dos dados" do Play Console.

### Passo a passo no AdMob

1. Entre em admob.google.com com uma conta Google e conclua o cadastro (país, fuso,
   dados de pagamento e, mais tarde, o PIN de endereço enviado pelo Google).
2. Apps › Adicionar app › Android. Se o app ainda não está na Play Store, escolha
   "Não" e informe o nome; depois de publicar, vincule o app à ficha da loja.
3. Dentro do app: Blocos de anúncios › Banner. Copie o **ID do app** (com `~`) e o
   **ID do bloco** (com `/`) para `ads.local.env`.
4. Em Privacidade e mensagens, crie a mensagem de consentimento (GDPR) para o app,
   senão o formulário do UMP não aparece onde a lei exige.
5. No Play Console, em Segurança dos dados e Conteúdo do app › ID de publicidade,
   declare o uso de anúncios e do ID de publicidade.
6. Para testar com IDs reais sem arriscar a conta, cadastre seu celular como
   dispositivo de teste no AdMob. **Nunca toque nos seus próprios anúncios**: pode
   suspender a conta.
7. Blocos novos podem levar horas para começar a exibir; nos primeiros dias é normal
   o banner não aparecer ou aparecer vazio.
