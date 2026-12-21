# Roteiro de testes

## Interno (3–5 pessoas, 2–3 dias)

Objetivo: achar o que quebra e o que confunde, antes do teste fechado.
Entregue o APK/AAB interno e peça que cada pessoa execute **sem ajuda**:

1. Abrir o app pela primeira vez, passar pela tela de boas-vindas.
2. Criar um contador, tocar 20 vezes rápido, desfazer 3.
3. Fechar o app à força logo depois de um toque e reabrir: o valor deve estar lá (RN-07).
4. Pausar, tentar tocar, retomar.
5. Encerrar a sessão e ler o resumo.
6. Exportar CSV e abrir numa planilha: acentos e separador corretos?
7. Fazer backup, apagar todos os dados, restaurar o backup.
8. Criar mais de 5 contadores no plano grátis e ver a mensagem do limite.
9. Usar os botões de volume (P-02) em pelo menos 2 marcas de aparelho.
10. Tela bloqueada: o valor não muda sem querer no bolso?

Pergunte no fim: "Para que você usaria isto?", "O que você esperou e não achou?",
"Pagaria R$ 9,90 por quê?" (valida o Pro, e responde à dúvida de utilidade).

### Registro

| Pessoa | Aparelho/Android | Passo | O que aconteceu | Gravidade |
|--------|------------------|-------|-----------------|-----------|

Gravidade: **bloqueia** (perde dado ou trava), **atrapalha**, **detalhe**.
Perda de dado ou contagem errada sempre vem antes de qualquer outra coisa.

## Fechado (18 convidados, 12 testadores válidos, 14 dias)

- Convide 18 pessoas; o Google conta testadores que **mantêm o app instalado** por
  14 dias (conferir a regra vigente no Console).
- Comece com anúncios **desligados** (seção 11.1 da proposta).
- Dia 0: mensagem com o link e três tarefas simples. Dia 3, 7 e 12: lembrete curto.
- Peça uso real, não só abrir: pelo menos uma sessão completa e uma exportação.
- Canal único de feedback (grupo ou formulário). Responda rápido.

### Critérios para pedir produção

- [ ] 12+ testadores válidos por 14 dias seguidos
- [ ] Nenhuma falha que perde dado ou contagem
- [ ] Taxa de falhas no Play Console baixa e sem travamento recorrente
- [ ] Política de privacidade final publicada
- [ ] Ficha da loja completa (`docs/play-store.md`)
