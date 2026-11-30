# VitalPulse

Aplicativo iOS (Swift / SwiftUI) focado em leitura local de métricas de atividade e recuperação a partir do Apple HealthKit, compilado em nuvem via GitHub Actions (sem Mac local) para instalação com Apple ID gratuito (via `xtool`, Sideloadly ou AltStore).

## Fases do Projeto

- **Fase A0 (Concluída):** Viabilidade do HealthKit iPhone-only (`HKQuantityType(.stepCount)` via `.cumulativeSum`), persistência local em `UserDefaults.standard` e assinatura preservando `com.apple.developer.healthkit`.
- **Fase A1 (Concluída):** Fundação visual com sistema de design único (`Phone/Theme/Theme.swift`), estado reativo (`@Observable`), cabeçalho global fixo, dock de 5 abas e screenshots automáticos no Simulador iOS.
- **Fase A2 (Concluída):** Leitura bruta completa dos 12 tipos do HealthKit (incluindo sono 18h→14h com prioridade Apple Watch e mesclagem de intervalos, e rotas GPS via `HKWorkoutRouteQuery`) com tela de conferência bruta.
- **Fase A3 (Atual):** Motores biométricos puros em `Shared/Engines/` (`BaselineEngine`, `SleepScoreEngine`, `FatigueEngine`, `StressEngine`, `BodyBatteryEngine` e `BiometricPipeline`), documentação transparente em [`Formulas.md`](Formulas.md), cache local versionado por modo (`Shared/Cache/DailySummaryCache.swift`), auditoria de cálculos na aba **Vitals** e suíte de testes unitários `XCTest` (`Tests/BiometricEnginesTests.swift`) no GitHub Actions.

### Arquitetura preparada para a Fase B (Apple Watch)

- `Phone/`: arquivos exclusivos de iOS (`Theme/`, `State/`, `Components/`, `Views/`, assets, `Info.plist`, entitlements). Todas as views consomem exclusivamente tokens de `Phone/Theme/Theme.swift`.
- `Shared/`: camada pura de modelos, cache, motores de cálculo e fontes de dados, importando **exclusivamente** `Foundation`, `HealthKit` e `CoreLocation` (apenas para `CLLocation` dentro de `HKWorkoutRouteQuery`), sem `UIKit`, `SwiftUI`, `Charts` ou `MapKit`.
- `Tests/`: testes unitários (`VitalPulseTests`) cobrindo os 5 motores biométricos e o `DailySummaryCache`.

## Política de Privacidade e Repositório Público

> **Regra de Zero Dados Pessoais:** Este repositório é **público**. É estritamente proibido versionar Apple ID, endereços de e-mail pessoais, perfis de provisionamento (`.mobileprovision`), certificados, capturas de tela reais do app Saúde ou qualquer dado pessoal.

## Artefatos do CI (GitHub Actions)

1. **`unit-tests`:** executa `VitalPulseTests` no Simulador iOS (em falha, publica `unit-tests-log-A3`).
2. **`VitalPulse-A3`:** contém `VitalPulse-A3.ipa` compilado em Release sem assinatura com entitlement `com.apple.developer.healthkit` injetado e auditado via `ldid -e`.
3. **`VitalPulse-A3-Screenshots`:** contém capturas automáticas no Simulador iOS em modo `-useMockData` (incluindo anel da Bateria Corporal calculado e cartões da Fase A3 em claro e escuro).
