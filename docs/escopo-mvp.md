# Escopo do MVP (resumo da Proposta v2.0 — 20/12/2026)

## Requisitos funcionais

| ID | Requisito | Aceite | Onde |
|----|-----------|--------|------|
| RF-01 | Criar, editar, arquivar e excluir contadores | Nome obrigatório | `features/counter_form`, `features/home`, `features/settings/archived_counters_screen.dart` |
| RF-02 | Somar/subtrair pela tela | Um evento por toque | `CountingEngine`, `features/counting` |
| RF-03 | Incremento configurável (1, 2, 5, 10…) | Vale também para volume | `Counter.step` |
| RF-04 | Botões de volume somam/subtraem na sessão ativa | Não altera volume do aparelho | `features/counting` (a validar) |
| RF-05 | Desfazer última alteração | Registra correção no modo auditável | `Ledger.undoTarget`, `CountingEngine` |
| RF-06 | Iniciar, pausar, retomar, encerrar sessão | Encerrada = só consulta | `CountingEngine` |
| RF-07 | Histórico com data, hora, tipo e valor | Saldo = eventos válidos | `Ledger`, `SessionSummary`, `features/history` |
| RF-08 | Zerar com confirmação reforçada | Nunca por toque único | `features/counting` |
| RF-09 | Som, vibração, tela ativa | Persistentes | `Counter` (som/vibração), `AppSettings` (tela ativa, volume) |
| RF-10 | Grupos e múltiplos contadores | Sem perder sessão atual | `Grouping`, `features/home` (seções por grupo), seletor no `counter_form` |
| RF-11 | Exportar sessão em CSV | Cabeçalho, eventos, horário, saldo final | `CsvExporter` |
| RF-12 | Backup/restauração local | Validar antes de substituir | `BackupCodec`, `features/settings` |
| RF-13 | 100% offline | Internet só p/ anúncio, compra, diagnóstico | — |

## Regras de negócio

| ID | Regra | Teste |
|----|-------|-------|
| RN-01 | Começa em zero, salvo valor inicial explícito | `ledger_test` |
| RN-02 | Saldo = inicial + incrementos − decrementos válidos | `ledger_test` |
| RN-03 | Desfazer no modo auditável cria vínculo de reversão | `counting_engine_test` |
| RN-04 | Sessão encerrada não aceita eventos | `counting_engine_test` |
| RN-05 | Zerar exige confirmação e registra saldo anterior | `counting_engine_test` (registro) |
| RN-06 | Evento gravado em transação antes da UI | `CountingController` |
| RN-07 | Fechamento inesperado não perde último evento confirmado | consequência de RN-06 |
| RN-08 | Excluir contador com histórico exige confirmação | `features/home` |
| RN-09 | CSV com data/hora local, id da sessão, separador de planilha | `csv_exporter_test` |
| RN-10 | Sem anúncios na contagem e com sessão ativa | `ad_policy_test` e `no_ads_on_counting_test` |

## Grátis × Pro

| Recurso | Grátis | Pro |
|---------|--------|-----|
| Contadores ativos | até 5 | ilimitados |
| Sessões no histórico | últimas 30 | ilimitado |
| CSV e backup | sim | sim |
| Anúncios | só fora da sessão | nenhum |
| Temas | claro/escuro | cores adicionais (8 cores de destaque; `ThemeAccent`, Configurações) |

Produto de compra: `contador_facil_pro_lifetime` (R$ 9,90 sugerido).

## Fora do MVP

Login/sincronização, backend, colaboração, widget, PDF/Excel, código de barras,
fotos/geolocalização, estoque/fiscal, IA, assinatura, iOS.
