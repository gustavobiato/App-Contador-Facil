# Instruções do repositório — Contador Fácil

- Idioma: código (identificadores) em inglês; textos de interface, docs e commits em português.
- Escopo fechado: só o que está em `docs/escopo-mvp.md`. Recurso novo vai para o backlog
  (seção "Fora do MVP"), salvo correção de falha, segurança ou política da Play Store.
- `lib/domain/` não importa Flutter nem Drift. Toda regra de negócio nova entra ali com teste.
- Todo comando de contagem passa por `CountingEngine.plan()` e é gravado com
  `CountingRepository.applyPlan()` (transação) **antes** de atualizar a interface (RN-06).
- Nunca exibir anúncio na tela de contagem nem com sessão ativa (RN-10).
- Não registrar nomes de contadores ou conteúdo do usuário em logs/diagnóstico.
- Antes de commitar: `flutter analyze` e `flutter test` sem erros.
- Referenciar IDs da proposta (RF-xx, RN-xx) em commits e testes quando aplicável.
