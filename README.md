# VitalPulse

Aplicativo iOS (Swift / SwiftUI) focado em leitura local de métricas de atividade e recuperação a partir do Apple HealthKit, compilado em nuvem via GitHub Actions (sem Mac local) para instalação com Apple ID gratuito (via `xtool`, Sideloadly ou AltStore).

## Fases do Projeto

- **Fase A0 (Concluída):** Viabilidade do HealthKit iPhone-only (`HKQuantityType(.stepCount)` via `HKStatisticsQuery` `.cumulativeSum`), persistência local em `UserDefaults.standard` e assinatura preservando `com.apple.developer.healthkit`.
- **Fase A1 (Concluída):** Fundação visual com sistema de design único (`Phone/Theme/Theme.swift`), estado reativo (`@Observable`), cabeçalho global fixo com anel da Bateria Corporal + seletor de data, dock inferior de 5 abas e screenshots automáticos no Simulador iOS.
- **Fase A2 (Atual):** Leitura bruta completa de todas as métricas do HealthKit (passos, calorias ativas/repouso via `.cumulativeSum`, FC de repouso, FC do dia, `VFC (SDNN)`, sono na janela noturna 18h→14h com prioridade Apple Watch e mesclagem de intervalos, frequência respiratória, temperatura do pulso, recuperação cardíaca 1 min e treinos + rotas GPS via `HKWorkoutRouteQuery`) com tela de conferência bruta na aba **Vitals**.

### Arquitetura preparada para a Fase B (Apple Watch)

- `Phone/`: arquivos exclusivos de iOS (`Theme/`, `State/`, `Components/`, `Views/`, assets, `Info.plist`, entitlements). Todas as views consomem exclusivamente tokens de `Phone/Theme/Theme.swift`.
- `Shared/`: camada pura de modelos, serviços de dados e persistência, importando **exclusivamente** `Foundation`, `HealthKit` e `CoreLocation` (apenas para ler `CLLocation` dentro de `HKWorkoutRouteQuery`), sem `UIKit`, `SwiftUI`, `Charts` ou `MapKit`.

## Política de Privacidade e Repositório Público

> **Regra de Zero Dados Pessoais:** Este repositório é **público**. É estritamente proibido versionar Apple ID, endereços de e-mail pessoais, perfis de provisionamento (`.mobileprovision`), certificados, capturas de tela reais do app Saúde ou qualquer dado pessoal.

## Artefatos do CI (GitHub Actions)

1. **`VitalPulse-A2`:** contém `VitalPulse-A2.ipa` compilado em Release sem assinatura com entitlement `com.apple.developer.healthkit` injetado e auditado via `ldid -e`.
2. **`VitalPulse-A2-Screenshots`:** contém capturas automáticas no Simulador iOS com dados sintéticos (`light_vitals.png`, `light_journal.png`, `light_timeline.png`, `light_stress.png`, `light_activity.png`, `dark_vitals.png`).
