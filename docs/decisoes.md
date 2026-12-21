# Decisões técnicas

## Tomadas no esboço

**D-01 — Domínio puro e motor de comandos.** Toda ação do usuário vira um
`CountCommand` (Increment, Decrement, Undo, Reset, Pause, Resume, End). O
`CountingEngine.plan()` valida as regras e devolve um `CommandPlan` (eventos a
inserir, eventos a apagar, novo status, novo saldo). O repositório aplica o plano
numa transação. Assim as regras são testáveis sem banco e sem Flutter.

**D-02 — Eventos sempre gravados; o modo auditável muda o desfazer.**
- Auditável: desfazer cria um evento `UNDO` com `revertsEventId` (RN-03).
- Não auditável: desfazer apaga fisicamente o evento desfeito.
Em ambos os modos o saldo é sempre derivável dos eventos (RN-02). O modo é
fixado na sessão ao iniciar (`Session.auditable`), para não misturar regras.

**D-03 — `seq` por sessão.** Cada evento tem número sequencial único por sessão
(chave única no banco). Ordena sem depender do relógio e impede duplicidade
em toques rápidos (cenário "Concorrência" da seção 15).

**D-04 — Saldo em cache na sessão.** `sessions.current_balance` é atualizado na
mesma transação do evento; o `Ledger` recalcula a partir dos eventos e os testes
garantem que os dois coincidem.

**D-05 — Zerar registra o saldo anterior** em `amount` do evento `RESET` (RN-05).
Desfazer um zeramento restaura esse valor.

**D-06 — Saldo negativo bloqueado por padrão.** Decremento que levaria abaixo de
zero é recusado (`allowNegative = false` no motor). Ver pendência P-01.

**D-07 — CSV:** separador `;`, UTF-8 com BOM, quebra `\r\n`, data/hora local
`aaaa-MM-dd HH:mm:ss`, coluna de saldo após cada evento e linha final
`SALDO_FINAL`. Campos que começam com `= + - @` recebem `'` para evitar injeção
de fórmula em planilhas.

**D-08 — Identificadores:** marca **LGCBTec**, contato `gustavobiato@gmail.com`.
`applicationId` **`br.com.lgcbtec.contador_facil`** (`flutter create --org br.com.lgcbtec`;
o prefixo não precisa ser um domínio registrado, só único na Play Store).
Nome do pacote Dart `contador_facil`. **Imutável depois da primeira publicação.**

**D-09 — Limite de 30 sessões (grátis) oculta, não apaga.** Sessões antigas
ficam no banco; ao comprar o Pro, reaparecem. Evita perda de dados.

**D-10 — Estado:** Riverpod só para injeção (`Provider`/`StreamProvider`);
controle da tela de contagem com `ChangeNotifier` simples. Troca futura não
afeta o domínio.

**D-11 — Datas em texto ISO-8601** no Drift (`build.yaml`) para manter
milissegundos no histórico.

**D-12 — Backup em JSON único** com `manifest` (formato, versão do esquema,
versão do app, data, contagens, SHA-256 de `data`). A restauração valida
formato, versão, checksum, contagens, referências, `seq` duplicado e saldo de
cada sessão antes de mostrar a confirmação; a troca da base é uma transação.

**D-13 — Som, vibração e incremento são por contador; tela ativa e botões de
volume são globais** (Configurações). Modo auditável e valor inicial alterados
valem a partir da próxima sessão.

**D-14 — Arquivar não apaga**: o contador sai da Início, não conta no limite de
5 e pode ser reativado em Configurações › Contadores arquivados.

**D-15 — Anúncios passam por uma regra única.** `AdPolicy.allowsBanner` só
libera banner na Início e nas Configurações, nunca no Pro, e só com `ADS_ENABLED`
na compilação e consentimento (UMP) resolvido. O widget `AdSlot` é o único ponto
de entrada e entra como `bottomNavigationBar`, sem deslocar controles. Um teste
falha se qualquer arquivo de `features/counting` mencionar anúncio, ou se o app
referenciar intersticial/recompensado. Por padrão os anúncios ficam desligados
(teste fechado inicial, seção 11.1).

**D-16 — Compras atrás de `PurchaseService`.** O app só conhece a interface;
`StubPurchaseService` (padrão) não vende nem concede nada, e
`DebugPurchaseService` (só com `kDebugMode`) concede o Pro para testar limites.
O estado Pro é cópia local do que a loja confirmou (funciona offline); a fonte
da verdade é "Restaurar compra". Falta a implementação com `in_app_purchase`.

**D-17 — Grupos:** "Sem grupo" aparece primeiro e sem cabeçalho quando não há
grupos; excluir um grupo devolve os contadores para "Sem grupo" (nada é apagado);
grupos entram no backup. Ordenação por `sortOrder` e nome (reordenar fica para
depois).

**D-23 — Compra Pro real.** `PlayPurchaseService` (`in_app_purchase`) implementa
`PurchaseService`: carrega preço, compra não consumível, restaura e reconhece a
compra (`completePurchase`). Pagamento pendente aprovado depois chega por
`lateGrants` e o `proSyncProvider` grava o Pro. Em release a loja é sempre a
real; em depuração o Pro é simulado, salvo `--dart-define=BILLING_ENABLED=true`.
Sem backend: a confirmação é aceita no aparelho (D-16). Reembolso/estorno: ver D-28.
**Ainda não coberto:** testes de ponta a ponta, que exigem o Play Console.

**D-24 — Cores do tema (Pro).** `ThemeAccent` (8 cores) em `AppSettings`; só a
verde-água é grátis. A cor usada é `accent.forPlan(isPro)`, então reembolso ou
falta de Pro volta à grátis sem apagar a escolha. Escolha em Configurações → Cor
do tema; quem não é Pro vê cadeado e cai na tela Pro. Não altera as cores dos
contadores (RF-01), que são livres.

**D-25 — Plugins atrás de provedores.** Tela ligada (`ScreenAwake`) e seletor de
backup (`BackupFilePicker`) ficam em `lib/app/platform_services.dart`; os testes
de tela trocam por versões falsas e usam banco real em memória (`runAsync`).
Acessibilidade da contagem: o rótulo falado ("Somar 1") está no próprio botão
(antes um `Semantics` com `excludeSemantics` escondia a ação de toque e o estado
desativado do leitor de tela); o texto dos botões encolhe com fonte grande; o saldo
é anunciado como região viva.

**D-26 — Campos de texto em diálogos pertencem ao diálogo.** Zerar, apagar tudo e
nome de grupo descartavam o `TextEditingController` logo depois do `showDialog`,
enquanto a animação de saída ainda desenhava o campo ("used after being
disposed", achado pelos testes de tela no CI). Agora `confirmByTyping` e
`askText` (`lib/features/common/text_dialogs.dart`) guardam o controlador num
`State`, com teste de regressão.

**D-27 — AdMob e consentimento (UMP) atrás de `AdsConsentService`.**
`AdMobConsentService` pede o consentimento a cada abertura, mostra o formulário
só se for exigido e só então inicia o SDK (`MobileAds.initialize`). Quem é Pro
nunca vê o formulário nem carrega o SDK. O `AdSlot` continua sendo o único
ponto de banner (RN-10) e usa o `AdBanner` (320x50), que não ocupa espaço
enquanto não carrega. Quando o UMP exige, as Configurações mostram "Opções de
privacidade dos anúncios". Os IDs padrão são os de TESTE do Google; os reais
entram só na compilação (`ADMOB_APP_ID` no manifesto, `ADMOB_BANNER_ID` no
Dart) e não vão para o Git. Como `android/` é gerado no CI,
`tool/patch_android_manifest.sh` acrescenta o ID do app e a permissão INTERNET.

**D-28 — Reembolso do Pro: conferência a cada abertura, revogação cautelosa.**
Sem backend, o app pergunta à loja (`queryPastPurchases`) uma vez por abertura se a
compra do Pro ainda existe, mas só para Pro gravado pela própria loja (`play`).
Resposta com erro, offline ou pagamento pendente é "sem resposta" e não muda nada.
Só duas respostas seguidas "sem a compra" (aberturas diferentes) tiram o Pro; uma
confirmação da loja zera a contagem (`pro_misses`). Quem pagou e perdeu o Pro por
trocar de conta do Google recupera em "Restaurar compra". A regra pura está em
`applyProCheck` (`lib/domain/purchase_state.dart`), com testes. Não há aviso na
tela ao revogar; os limites do plano grátis voltam a valer.

**D-18 — Boas-vindas** aparece uma vez (`welcome_seen` nas configurações).

**D-19 — Verificação por CI (verde desde `eddcf6b`).** `.github/workflows/ci.yml` gera a pasta `android/`
num diretório temporário, roda `build_runner`, `flutter analyze`, `flutter test`
e `flutter build apk --debug` a cada envio para `main`. Os logs ficam no
artefato "logs" da execução. Enquanto o código não é compilado localmente, é o
"compilador" do projeto: a primeira execução provavelmente trará erros a corrigir.
O CI também publica o APK de depuração como artefato "apk-debug" (14 dias) para
instalar num aparelho. Não assina nem publica nada na loja.

**D-20 — Apagar todos os dados (seção 14).** Em Configurações, exige digitar
`APAGAR`. Remove grupos, contadores, sessões e eventos (`deleteAllData`, uma
transação). Mantém configurações e o estado Pro: compra não é "dado de contagem"
e a fonte da verdade é a loja.

**D-21 — Política de privacidade no app.** Texto em `assets/politica_privacidade.md`,
exibido por `PrivacyScreen` com um leitor de Markdown mínimo (`SimpleMarkdown`),
sem dependência nova. O texto atual é **rascunho** com marcas `[CONFIRMAR]`.

**D-22 — Controlador de contagem:** uma falha inesperada na gravação devolve
`false`, mostra mensagem genérica e não trava a fila de comandos; o diagnóstico
registra só o tipo do erro, nunca nomes ou valores (CLAUDE.md).

## Pendências (decidir antes da etapa 3)

- **P-01** Permitir saldo negativo por contador (útil para "saídas")? Hoje: não.
- **P-02** Botões de volume: o esboço usa `Focus.onKeyEvent` do Flutter. Validar
  em aparelho real se o volume do sistema deixa de mudar; se não, implementar
  canal nativo no `MainActivity` (`dispatchKeyEvent`).
- **P-03** Confirmação reforçada do zerar: o esboço exige digitar `ZERAR`.
  Alternativa: manter pressionado 2 s. Testar com usuários no teste interno.
- **P-04** Sessão pausada aceita desfazer? Hoje: não (só sessão ativa conta).
- **P-05** *(decidida, confirmar)* Marca LGCBTec → `br.com.lgcbtec.contador_facil` (D-08).
  Confirmar antes do primeiro envio ao Play Console: nome do editor na conta (aparece
  na ficha da loja), se o produto sai como "LGCBTec" ou continua "BIMA TEC", e que
  não há marca ou app homônimo. Afeta a ficha e a política de privacidade.
- **P-06** Confirmar o preço do Pro (R$ 9,90 é sugestão) antes de criar o produto.
- **P-07** Política de privacidade (seção 14): a tela e o rascunho existem
  (D-21); falta revisão jurídica e preencher os `[CONFIRMAR]`
  (nome/razão social e CNPJ, data, público-alvo e se a versão publicada tem anúncios; os trechos de consentimento, compra e diagnóstico já descrevem o app atual). O e-mail
  de contato já está preenchido.
- **P-08** *(resolvida)* `DropdownButtonFormField` já usa `initialValue`.
- **P-09** *(corrigida, a confirmar no CI)* O Drift não gerou `REFERENCES` com
  `references()` (DDL conferido no CI). As chaves agora são `customConstraints`
  de tabela: `sessions → counters` e `count_events → sessions` com cascata,
  `counters.group_id → counter_groups` com `SET NULL`. Um teste confere o
  `PRAGMA foreign_key_list`, a recusa de sessão órfã e a cascata por SQL puro.
  As exclusões explícitas do repositório continuam como segunda proteção.
  Instalação que já tenha o banco antigo não ganha as chaves (esquema v1 não
  mudou de versão); sem lançamento, basta desinstalar e reinstalar o APK de teste.
- **P-10** 14 avisos `flutter/material.dart` obsoleto → pacote `material_ui`
  (Flutter 3.47+). Só informativo; migrar quando o pacote estabilizar.
- **P-11** Plugins `package_info_plus`, `share_plus` e `wakelock_plus` ainda aplicam
  o Kotlin Gradle Plugin; o Flutter avisa que versões futuras vão falhar. Atualizar
  os plugins quando houver versão compatível.
