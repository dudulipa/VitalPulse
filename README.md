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
- **Fase A8 — Rodada 1 (Concluída):** Polimento visual, estados unificados (`VitalSkeletonCard`, `VitalEmptyStateView`, `CalibrationBannerView`, `VitalErrorBannerView`), acessibilidade (Dynamic Type + VoiceOver + Landscape), cancelamento de tarefas concorrentes, I/O fora da Main Thread e pull-to-refresh universal.
- **Fase A9 (Concluída):** Sistema híbrido de Liquid Glass (`Phone/Theme/LiquidGlassModifiers.swift`), Arco da Bateria Corporal (~235°) com Sheet de Readiness (`ReadinessSheetView` + `ReadinessEngine`) e reformulação da aba `Stress` (4 personagens vetoriais, matriz semanal `7×12`, rosca `SectorMark` e horários mais estressantes).
- **Fase A8 — Rodada 2 (Atual):** Refinamento visual cirúrgico baseado nos testes em dispositivo físico:
  1. **Bateria Corporal acompanhando o scroll:** barra superior fixa enxuta (`TopNavigationBarView`) e arco 235° (`BodyBatteryHeroView`) integrado ao `ScrollView` com folga inferior segura acima do dock flutuante em todas as 5 abas.
  2. **Cards `Vitals` minimalistas com cápsula vertical:** componente `VerticalBaselineGaugeView` com trilha vertical, marcas de limite e marcador luminoso semântico; cards limpos com ícone monocromático, valor + unidade e status em 1 palavra.
  3. **Modal universal de histórico enxuto (`MetricHistoryModalView`):** topo limpo com título e botão circular `xmark`, seletor `7d | 30d | 90d`, faixa única de resumo reativa ao toque, eixo X sem truncamento e `DisclosureGroup("Detalhes de hoje")` recolhido por padrão.
  4. **Aba `Journal` moderna:** grid 2×2 de anéis circulares em `Metas do Dia`, chips fluidos em `Capsule` via `FlowLayout` nativo no `Check-in Rápido`, campo minimalista em `Nota do Dia` e atalho discreto de backup JSON no rodapé.

### Arquitetura preparada para a Fase B (Apple Watch)

- `Phone/`: arquivos exclusivos de iOS (`Theme/`, `State/`, `Utils/`, `Components/`, `Views/` — incluindo `import Charts` e `import MapKit` exclusivamente em `Phone/Views/`).
- `Shared/`: camada pura de modelos, cache, journal e motores (`Biometric`, `Activity`, `History`, `StressAnalytics`, `Readiness`), importando **exclusivamente** `Foundation`, `HealthKit` e `CoreLocation` (sem `UIKit`, `SwiftUI`, `Charts`, `MapKit` ou `UniformTypeIdentifiers`).
- `Tests/`: suíte `VitalPulseTests` cobrindo todos os motores biométricos, Journal, Charts, Activity, History, AppPolish e `StressAnalyticsAndReadinessTests`.

## Política de Privacidade e Repositório Público

> **Regra de Zero Dados Pessoais:** Este repositório é **público**. É estritamente proibido versionar Apple ID, endereços de e-mail pessoais, perfis de provisionamento (`.mobileprovision`), certificados, capturas de tela reais do app Saúde ou qualquer dado pessoal.

## Artefatos do CI (GitHub Actions)

1. **`unit-tests`:** executa toda a suíte `VitalPulseTests` no Simulador iOS (log `unit-tests-log-A8-R2` em falha).
2. **`VitalPulse-A8-R2`:** contém `VitalPulse-A8-R2.ipa` compilado em Release sem assinatura com entitlement `com.apple.developer.healthkit` injetado e auditado via `ldid -e`.
3. **`VitalPulse-A8-R2-Screenshots`:** contém 9 capturas automáticas em `-useMockData` (`dark_vitals.png`, `light_vitals.png`, `dark_journal.png`, `light_journal.png`, `dark_history_sleep.png`, `light_history_sleep.png`, `dark_timeline.png`, `dark_stress.png`, `dark_activity.png`).
