# VitalPulse

Aplicativo iOS (Swift / SwiftUI) focado em leitura local de métricas de atividade e recuperação a partir do Apple HealthKit, compilado em nuvem via GitHub Actions (sem Mac local) para instalação com Apple ID gratuito (via `xtool`, Sideloadly ou AltStore).

## Fases do Projeto

- **Fase A0 (Concluída):** Viabilidade do HealthKit iPhone-only (`HKQuantityType(.stepCount)` via `.cumulativeSum`), persistência local em `UserDefaults.standard` e assinatura preservando `com.apple.developer.healthkit`.
- **Fase A1 (Concluída):** Fundação visual com sistema de design único (`Phone/Theme/Theme.swift`), estado reativo (`@Observable`), cabeçalho global fixo, dock de 5 abas e screenshots automáticos no Simulador iOS.
- **Fase A2 (Concluída):** Leitura bruta completa dos 12 tipos do HealthKit (incluindo sono 18h→14h com prioridade Apple Watch e mesclagem de intervalos, e rotas GPS via `HKWorkoutRouteQuery`).
- **Fase A3 (Concluída):** Motores biométricos puros em `Shared/Engines/`, documentação em [`Formulas.md`](Formulas.md), cache local versionado (`Shared/Cache/DailySummaryCache.swift`) e testes unitários `XCTest`.
- **Fase A4 (Concluída):** Abas definitivas **`Vitals`** e **`Journal`**, metas pessoais, tags manuais e exportação/importação de backup em JSON.
- **Fase A5 (Concluída):** Abas definitivas **`Timeline`** e **`Stress`** com gráficos interativos de 24h (`00h–24h`) em `Swift Charts`, segmentação pura em `Shared/Engines/ChartSeriesBuilder.swift` e inspeção por toque/arrasto.
- **Fase A6 (Concluída):** Aba definitiva **`Activity`** com filtro de período (`7 dias`, `30 dias`, `90 dias`, `Tudo`), leitura sob demanda de detalhes do treino, **Baseline por Esporte** (90 dias, ≥ 3 treinos), **Mapa GPS** (`MapKit`), **Zonas Cardíacas Z1–Z5** e **Recuperação Cardíaca (1 min)**.
- **Fase A7 (Concluída):** **Histórico Universal de 7, 30 e 90 dias** ao tocar em qualquer card de todas as abas (`Vitals`, `Journal`, `Timeline`, `Stress`, `Activity` e Anel da Bateria no cabeçalho global), leitura em lote de 90 dias com cache v2 e modal interativo `MetricHistoryModalView`.
- **Fase A8 — Rodada 1 (Atual):** Refinamento completo de UI/UX (contraste WCAG AA no Claro e Escuro, `.vitalCardStyle()`, `.monospacedDigit()`, `.sensoryFeedback`, respeito a `accessibilityReduceMotion`), componentes unificados de estado (`VitalSkeletonCard`, `LoadingStateView`, `VitalEmptyStateView`, `CalibrationBannerView`, `VitalErrorBannerView`), responsividade a Dynamic Type (acessibilidade) e orientação horizontal (`GlobalHeaderView` compacto), VoiceOver completo, cancelamento de tarefas concorrentes, cache I/O fora da Main Thread, pull-to-refresh universal (`.refreshable`), cenários mock (`normal` / `empty` / `calibrating`) e matriz completa de 14 prints no CI.

### Arquitetura preparada para a Fase B (Apple Watch)

- `Phone/`: arquivos exclusivos de iOS (`Theme/`, `State/`, `Utils/`, `Components/`, `Views/` — incluindo `import Charts` e `import MapKit` exclusivamente em `Phone/Views/`). Todas as views consomem exclusivamente tokens de `Phone/Theme/Theme.swift`.
- `Shared/`: camada pura de modelos, cache, journal, motores biométricos, de atividade e de histórico, importando **exclusivamente** `Foundation`, `HealthKit` e `CoreLocation` (sem `UIKit`, `SwiftUI`, `Charts`, `MapKit` ou `UniformTypeIdentifiers`).
- `Tests/`: testes unitários (`VitalPulseTests`) cobrindo `BiometricEnginesTests`, `JournalStoreTests`, `ChartSeriesBuilderTests`, `ActivityEngineTests`, `HistoryEngineTests` e `AppPolishTests`.

## Política de Privacidade e Repositório Público

> **Regra de Zero Dados Pessoais:** Este repositório é **público**. É estritamente proibido versionar Apple ID, endereços de e-mail pessoais, perfis de provisionamento (`.mobileprovision`), certificados, capturas de tela reais do app Saúde ou qualquer dado pessoal.

## Artefatos do CI (GitHub Actions)

1. **`unit-tests`:** executa toda a suíte `VitalPulseTests` (incluindo `AppPolishTests`) no Simulador iOS (log `unit-tests-log-A8` em falha).
2. **`VitalPulse-A8`:** contém `VitalPulse-A8.ipa` compilado em Release sem assinatura com entitlement `com.apple.developer.healthkit` injetado e auditado via `ldid -e`.
3. **`VitalPulse-A8-Screenshots`:** contém a matriz completa de 14 capturas automáticas em `-useMockData` (5 abas Modo Claro + 5 abas Modo Escuro + `state_empty_vitals.png` + `state_calibrating_vitals.png` + `a11y_large_vitals.png` + `a11y_large_timeline.png`).
