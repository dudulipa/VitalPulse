# VitalPulse

Aplicativo iOS (Swift / SwiftUI) focado em leitura local de métricas de atividade e recuperação a partir do Apple HealthKit, compilado em nuvem via GitHub Actions (sem Mac local) para instalação com Apple ID gratuito (via `xtool`, Sideloadly ou AltStore).

## Fases do Projeto

- **Fase A0 (Concluída):** Viabilidade do HealthKit iPhone-only (`HKQuantityType(.stepCount)` via `.cumulativeSum`), persistência local em `UserDefaults.standard` e assinatura preservando `com.apple.developer.healthkit`.
- **Fase A1 (Concluída):** Fundação visual com sistema de design único (`Phone/Theme/Theme.swift`), estado reativo (`@Observable`), cabeçalho global fixo, dock de 5 abas e screenshots automáticos no Simulador iOS.
- **Fase A2 (Concluída):** Leitura bruta completa dos 12 tipos do HealthKit (incluindo sono 18h→14h com prioridade Apple Watch e mesclagem de intervalos, e rotas GPS via `HKWorkoutRouteQuery`).
- **Fase A3 (Concluída):** Motores biométricos puros em `Shared/Engines/`, documentação em [`Formulas.md`](Formulas.md), cache local versionado (`Shared/Cache/DailySummaryCache.swift`) e testes unitários `XCTest`.
- **Fase A4 (Concluída):** Abas definitivas **`Vitals`** e **`Journal`**, metas pessoais, tags manuais e exportação/importação de backup em JSON.
- **Fase A5 (Atual):** Abas definitivas **`Timeline`** e **`Stress`** com gráficos interativos de 24h (`00h–24h`) em `Swift Charts`, builder puro de segmentação em `Shared/Engines/ChartSeriesBuilder.swift` (quebrando segmentos em lacunas `"Sem dados"` e treinos, com estilo tracejado para blocos interpolados de 30 min e inspeção por toque/arrasto) e suíte `ChartSeriesBuilderTests`.

### Arquitetura preparada para a Fase B (Apple Watch)

- `Phone/`: arquivos exclusivos de iOS (`Theme/`, `State/`, `Utils/`, `Components/`, `Views/` — incluindo `import Charts` exclusivamente em `Phone/Views/`). Todas as views consomem exclusivamente tokens de `Phone/Theme/Theme.swift`.
- `Shared/`: camada pura de modelos, cache, journal, motores biométricos e builders de séries 24h, importando **exclusivamente** `Foundation`, `HealthKit` e `CoreLocation` (sem `UIKit`, `SwiftUI`, `Charts`, `MapKit` ou `UniformTypeIdentifiers`).
- `Tests/`: testes unitários (`VitalPulseTests`) cobrindo `BiometricEnginesTests`, `JournalStoreTests` e `ChartSeriesBuilderTests`.

## Política de Privacidade e Repositório Público

> **Regra de Zero Dados Pessoais:** Este repositório é **público**. É estritamente proibido versionar Apple ID, endereços de e-mail pessoais, perfis de provisionamento (`.mobileprovision`), certificados, capturas de tela reais do app Saúde ou qualquer dado pessoal.

## Artefatos do CI (GitHub Actions)

1. **`unit-tests`:** executa `BiometricEnginesTests`, `JournalStoreTests` e `ChartSeriesBuilderTests` no Simulador iOS (log `unit-tests-log-A5` em falha).
2. **`VitalPulse-A5`:** contém `VitalPulse-A5.ipa` compilado em Release sem assinatura com entitlement `com.apple.developer.healthkit` injetado e auditado via `ldid -e`.
3. **`VitalPulse-A5-Screenshots`:** contém 8 capturas automáticas em `-useMockData` (5 abas em modo claro + `dark_vitals.png`, `dark_timeline.png` e `dark_stress.png`).
