# Contador Fácil: Histórico

> Conte, corrija e exporte. Cada alteração pode ficar registrada.

Aplicativo Android **offline-first** da BIMA TEC: contagem rápida com histórico
confiável, desfazer e exportação CSV, **sem anúncios durante a sessão ativa**.

- Plataforma: Android (Google Play). Flutter + Dart.
- Sem cadastro, sem backend no MVP.
- Monetização: grátis com publicidade discreta (fora da contagem) + compra Pro definitiva.

## Estado atual

Esboço inicial (etapas 1 e 2 do roadmap): domínio completo e testado por unidade,
esquema do banco (Drift) e telas iniciais (Início e Contagem).
Ver [`docs/roadmap.md`](docs/roadmap.md).

## Primeiros passos

O repositório ainda não tem a pasta `android/` (gerada pelo Flutter). Na raiz:

```bash
# 1. Gera a plataforma Android sem sobrescrever lib/ e test/
flutter create --platforms=android --org br.com.bimatec --project-name contador_facil .

# 2. Dependências e código gerado do Drift
flutter pub get
dart run build_runner build --delete-conflicting-outputs

# 3. Testes e execução
flutter test
flutter run
```

Depois do passo 1, ajuste o `applicationId` em `android/app/build.gradle(.kts)` para
`br.com.bimatec.contadorfacil` (ver `docs/decisoes.md`, D-08).

## Estrutura

```
lib/
  domain/      regras puras (sem Flutter): modelos, ledger, motor de comandos, CSV, limites
  data/        banco SQLite (Drift) e repositório
  features/    telas por funcionalidade (home, counting)
  app/         MaterialApp, tema, injeção de dependências
test/domain/   testes unitários das regras (RN-01 a RN-09)
docs/          escopo do MVP, decisões técnicas, roadmap
```

## Documentos

- [`docs/escopo-mvp.md`](docs/escopo-mvp.md): requisitos RF/RN resumidos da proposta v2.0
- [`docs/decisoes.md`](docs/decisoes.md): decisões técnicas e pontos em aberto
- [`docs/roadmap.md`](docs/roadmap.md): etapas e checklist
