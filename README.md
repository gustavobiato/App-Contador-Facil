# Contador Fácil: Histórico

> Conte, corrija e exporte. Cada alteração pode ficar registrada.

Aplicativo Android **offline-first** (LGCBTec): contagem rápida com histórico
confiável, desfazer e exportação CSV, **sem anúncios durante a sessão ativa**.

- Plataforma: Android (Google Play). Flutter + Dart.
- Sem cadastro, sem backend no MVP.
- Monetização: grátis com publicidade discreta (fora da contagem) + compra Pro definitiva.

## Estado atual

Esboço das etapas 1 a 4 do roadmap: domínio com testes, banco Drift com teste
de integração, telas de Início, Contagem, Histórico, Resumo da sessão e
Configurações (tema, volume, tela ativa, backup e restauração), grupos de
contadores, boas-vindas, tela Pro e regra de anúncios (compra pelo Google Play; AdMob e consentimento integrados, desligados por padrão).
**O CI está verde (análise, mais de 110 testes, APK de depuração), mas o código ainda não foi compilado localmente nem testado num aparelho.** O GitHub Actions (`.github/workflows/ci.yml`) roda `build_runner`, `flutter analyze`, `flutter test` e `flutter build apk --debug` a cada envio; veja o resultado na aba *Actions* e baixe o APK no artefato `apk-debug`.
Ver [`docs/roadmap.md`](docs/roadmap.md).

## Primeiros passos

O repositório ainda não tem a pasta `android/` (gerada pelo Flutter). Na raiz:

```bash
# 1. Gera a plataforma Android sem sobrescrever lib/ e test/
flutter create --platforms=android --org br.com.lgcbtec --project-name contador_facil .

# 2. Dependências e código gerado do Drift
flutter pub get
dart run build_runner build --delete-conflicting-outputs

# 3. Testes e execução
# (os testes de test/data usam SQLite do sistema; no Windows, coloque
#  sqlite3.dll no PATH ou rode só `flutter test test/domain`)
flutter test
flutter run
```

O passo 1 já gera o `applicationId` `br.com.lgcbtec.contador_facil` (ver `docs/decisoes.md`, D-08).

## Estrutura

```
lib/
  domain/      regras puras (sem Flutter): modelos, ledger, motor de comandos, CSV, limites
  data/        banco SQLite (Drift) e repositório
  features/    telas: welcome, home, counter_form, counting, history, settings, pro, ads
  app/         MaterialApp, tema, injeção de dependências
test/domain/   testes unitários das regras (RN-01 a RN-09), resumo e backup
test/data/     integração com SQLite em memória
test/features/ controlador da tela de contagem
test/policy/   regras de código (sem anúncios na contagem)
assets/        política de privacidade (rascunho)
docs/          escopo do MVP, decisões técnicas, roadmap
```

## Documentos

- [`docs/escopo-mvp.md`](docs/escopo-mvp.md): requisitos RF/RN resumidos da proposta v2.0
- [`docs/decisoes.md`](docs/decisoes.md): decisões técnicas e pontos em aberto
- [`docs/roadmap.md`](docs/roadmap.md): etapas e checklist
- [`docs/publicacao-android.md`](docs/publicacao-android.md): `applicationId`, manifesto, assinatura e AAB
- [`docs/play-store.md`](docs/play-store.md): textos da ficha, segurança dos dados, classificação
- [`docs/teste-fechado.md`](docs/teste-fechado.md): roteiro dos testes interno e fechado
