# Roadmap

| Etapa | Entrega | Estimativa | Status |
|-------|---------|------------|--------|
| 1. Fundação | Projeto, arquitetura, tema, navegação, banco | 1–2 dias | **esboçado** — falta `flutter create` e rodar build_runner |
| 2. Núcleo | Contadores, sessões, eventos, saldo, desfazer | 3 dias | **domínio pronto e testado**; integração com banco esboçada |
| 3. Experiência | Volume, som, vibração, bloqueio, tela ativa, histórico | 2–3 dias | **esboçado**: configurações, formulário completo, histórico e resumo; grupos (RF-10) esboçados; falta validar volume em aparelho (P-02) |
| 4. Dados | CSV, backup, restauração, migrações | 2 dias | **esboçado**: CSV e backup compartilháveis, restauração validada; falta teste de migração (só existe v1) |
| 5. Monetização | Billing, restauração, anúncios controlados | 1–2 dias | **Billing esboçado** (`PlayPurchaseService`, compra e restauração); falta criar o produto no Play Console e testar com conta de teste; anúncios (AdMob + UMP) integrados e desligados por padrão (D-27) |
| 6. Qualidade | Testes, acessibilidade, política, página da loja | 2–3 dias | **parcial**: CI, testes do controlador, política (rascunho) e apagar dados prontos; textos da loja em `docs/`; falta acessibilidade e testes de widget |
| 7. Teste interno | 3–5 pessoas | 2–3 dias | roteiro em [`docs/teste-fechado.md`](teste-fechado.md) |
| 8. Teste fechado | 18 convidados, 14 dias | 14 dias | roteiro em [`docs/teste-fechado.md`](teste-fechado.md) |
| 9. Produção | Revisão Google | até ~7 dias | — |

## Próximos passos imediatos

- [x] CI verde: `build_runner`, `analyze`, 75 testes e APK de depuração compilam
- [ ] Baixar o artefato `apk-debug` (aba Actions) e instalar num aparelho Android para o teste manual
- [x] Chaves estrangeiras do banco declaradas como restrições de tabela (P-09; confirmar no CI)
- [x] Cores do tema exclusivas do Pro (D-24)
- [ ] `flutter create` + ajustar `applicationId` (README e [`docs/publicacao-android.md`](publicacao-android.md))
- [ ] Validar botões de volume em aparelho real (P-02)
- [ ] Teste manual: fechar o app logo após um toque e reabrir (RN-07)
- [x] Testes de widget: contagem, zerar, pausa, encerrar, volume, tela ligada, acessibilidade (alvo de toque, rótulos, fonte 200%), restaurar e apagar tudo — plugins isolados em `lib/app/platform_services.dart`
- [x] Billing com `in_app_purchase` escrito (D-23)
- [ ] Criar o produto `contador_facil_pro_lifetime` no Play Console, cadastrar conta de teste de licença e testar compra, cancelamento, pendente e restauração numa faixa interna
- [x] Reembolso do Pro revoga o acesso (D-28), com duas conferências seguidas
- [x] AdMob + consentimento UMP integrados (D-27), desligados por padrão (`ADS_ENABLED`); testado só com IDs de teste
- [ ] Criar o app e a unidade de banner no AdMob e compilar com os IDs reais (fora do Git)
- [x] Tela de política de privacidade (rascunho; falta revisão jurídica — P-07)
- [x] Apagar todos os dados (seção 14)
- [ ] Teste de migração quando existir esquema v2
