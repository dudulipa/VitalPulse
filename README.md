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
- **Fase A7 (Concluída):** **Histórico Universal de 7, 30 e 90 dias** ao tocar em qualquer card de todas as abas (`Vitals`, `Journal`, `Timeline`, `Stress`, `Activity` e Bateria Corporal no cabeçalho global), leitura em lote de 90 dias com cache v2 e modal interativo `MetricHistoryModalView`.
- **Fase A8 (Concluída):** Polimento visual, estados unificados (`VitalSkeletonCard`, `VitalEmptyStateView`, `CalibrationBannerView`, `VitalErrorBannerView`), acessibilidade (Dynamic Type + VoiceOver + Landscape), cancelamento de tarefas concorrentes, I/O fora da Main Thread e pull-to-refresh universal.
- **Fase A9 (Atual):** Refinamento completo de UI iOS:
  1. **Sistema híbrido de Liquid Glass** (`Phone/Theme/LiquidGlassModifiers.swift`) compatível com iOS 17–18 (fallback `.ultraThinMaterial` + borda especular) e iOS 26+ (`.glassEffect(.regular.interactive(), in:)` + `GlassEffectContainer`) aplicado no **dock flutuante em cápsula**, cabeçalho global e seletores segmentados (mantendo cards de conteúdo foscos).
  2. **Arco da Bateria Corporal (~235°)** (`BodyBatteryArcView`) de destaque com indicador luminoso deslizante, cor dinâmica por faixa (`Ready` / `Moderado` / `Recuperar`) e **Sheet de Readiness** (`ReadinessSheetView` + `Shared/Engines/ReadinessEngine.swift`).
  3. **Reformulação completa da aba `Stress`**: 4 personagens vetoriais em código (`StressMoodCharacterView`: Great / Normal / Pay Attention / Overload), matriz semanal `7×12` de blocos de 2h (`StressPatternMatrixView`), gráfico de rosca `SectorMark` (`StressLevelsDonutView`) e insight de horários mais estressantes (`MostStressfulHoursView` + `Shared/Engines/StressAnalyticsEngine.swift`).
  4. **Geometria concêntrica squircle (`Phone/Theme/VitalTheme.swift`)** com containers externos `28pt`, cards internos `20pt`, badges circulares `28×28pt`, ícones circulares de status e barra de faixa em cápsula nos 6 cards de `Vitals`.

### Arquitetura preparada para a Fase B (Apple Watch)

- `Phone/`: arquivos exclusivos de iOS (`Theme/`, `State/`, `Utils/`, `Components/`, `Views/` — incluindo `import Charts` e `import MapKit` exclusivamente em `Phone/Views/`).
- `Shared/`: camada pura de modelos, cache, journal e motores (`Biometric`, `Activity`, `History`, `StressAnalytics`, `Readiness`), importando **exclusivamente** `Foundation`, `HealthKit` e `CoreLocation` (sem `UIKit`, `SwiftUI`, `Charts`, `MapKit` ou `UniformTypeIdentifiers`).
- `Tests/`: suíte `VitalPulseTests` cobrindo todos os motores biométricos, Journal, Charts, Activity, History, AppPolish e `StressAnalyticsAndReadinessTests`.

## Política de Privacidade e Repositório Público

> **Regra de Zero Dados Pessoais:** Este repositório é **público**. É estritamente proibido versionar Apple ID, endereços de e-mail pessoais, perfis de provisionamento (`.mobileprovision`), certificados, capturas de tela reais do app Saúde ou qualquer dado pessoal.

## Artefatos do CI (GitHub Actions)

1. **`unit-tests`:** executa toda a suíte `VitalPulseTests` no Simulador iOS (log `unit-tests-log-A9` em falha).
2. **`VitalPulse-A9`:** contém `VitalPulse-A9.ipa` compilado em Release sem assinatura com entitlement `com.apple.developer.healthkit` injetado e auditado via `ldid -e`.
3. **`VitalPulse-A9-Screenshots`:** contém 11 capturas automáticas em `-useMockData` (5 abas Modo Claro + 5 abas Modo Escuro + `dark_readiness_sheet.png`).
