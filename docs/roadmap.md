# Roadmap

| Etapa | Entrega | Estimativa | Status |
|-------|---------|------------|--------|
| 1. Fundação | Projeto, arquitetura, tema, navegação, banco | 1–2 dias | **esboçado** — falta `flutter create` e rodar build_runner |
| 2. Núcleo | Contadores, sessões, eventos, saldo, desfazer | 3 dias | **domínio pronto e testado**; integração com banco esboçada |
| 3. Experiência | Volume, som, vibração, bloqueio, tela ativa, histórico | 2–3 dias | parcial (bloqueio, som, vibração, tela ativa básicos) |
| 4. Dados | CSV, backup, restauração, migrações | 2 dias | CSV no domínio; falta compartilhar e backup |
| 5. Monetização | Billing, restauração, anúncios controlados | 1–2 dias | — |
| 6. Qualidade | Testes, acessibilidade, política, página da loja | 2–3 dias | — |
| 7. Teste interno | 3–5 pessoas | 2–3 dias | — |
| 8. Teste fechado | 18 convidados, 14 dias | 14 dias | — |
| 9. Produção | Revisão Google | até ~7 dias | — |

## Próximos passos imediatos

- [ ] `flutter create` + ajustar `applicationId` (README)
- [ ] `build_runner` e `flutter analyze` limpos
- [ ] Teste de integração do repositório com banco em memória (`NativeDatabase.memory()`)
- [ ] Teste de 10 mil eventos (persistência + tempo de cálculo)
- [ ] Validar botões de volume em aparelho real (P-02)
- [ ] Tela de criar/editar contador completa (cor, som, vibração)
- [ ] Tela de histórico e resumo da sessão
- [ ] Compartilhar CSV (`share_plus`)
