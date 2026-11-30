# VitalPulse

Aplicativo iOS (Swift / SwiftUI) focado em leitura local de métricas de atividade e recuperação a partir do Apple HealthKit, compilado em nuvem via GitHub Actions (sem Mac local) para instalação com Apple ID gratuito (via `xtool`, Sideloadly ou AltStore).

## Fases do Projeto

- **Fase A0 (Concluída):** Viabilidade do HealthKit iPhone-only (`HKQuantityType(.stepCount)` via `.cumulativeSum`), persistência local em `UserDefaults.standard` e assinatura preservando `com.apple.developer.healthkit`.
- **Fase A1 (Concluída):** Fundação visual com sistema de design único (`Phone/Theme/Theme.swift`), estado reativo (`@Observable`), cabeçalho global fixo, dock de 5 abas e screenshots automáticos no Simulador iOS.
- **Fase A2 (Concluída):** Leitura bruta completa dos 12 tipos do HealthKit (incluindo sono 18h→14h com prioridade Apple Watch e mesclagem de intervalos, e rotas GPS via `HKWorkoutRouteQuery`).
- **Fase A3 (Concluída):** Motores biométricos puros em `Shared/Engines/`, documentação em [`Formulas.md`](Formulas.md), cache local versionado (`Shared/Cache/DailySummaryCache.swift`) e testes unitários `XCTest`.
- **Fase A4 (Atual):** Abas definitivas **`Vitals`** (6 cards com Modo Grade 2×3 / Modo Compacto e folha de `"Entradas usadas"`) e **`Journal`** (metas automáticas diárias, check-in rápido com 8 tags manuais, nota diária por `dayKey` e backup JSON), tela completa de **Perfil / Metas / Backup JSON** (exportação `.fileExporter` e importação `.fileImporter` com `.merge` / `.replace`), conexão da meta de sono ao `SleepScoreEngine` e suíte expandida (`BiometricEnginesTests` + `JournalStoreTests`).

### Arquitetura preparada para a Fase B (Apple Watch)

- `Phone/`: arquivos exclusivos de iOS (`Theme/`, `State/`, `Utils/`, `Components/`, `Views/`, assets, `Info.plist`, entitlements). Todas as views consomem exclusivamente tokens de `Phone/Theme/Theme.swift`.
- `Shared/`: camada pura de modelos, cache, journal, motores biométricos e fontes de dados, importando **exclusivamente** `Foundation`, `HealthKit` e `CoreLocation`, sem `UIKit`, `SwiftUI`, `Charts`, `MapKit` ou `UniformTypeIdentifiers`.
- `Tests/`: testes unitários (`VitalPulseTests`) cobrindo os 5 motores biométricos, `DailySummaryCache` e `JournalStore`.

## Política de Privacidade e Repositório Público

> **Regra de Zero Dados Pessoais:** Este repositório é **público**. É estritamente proibido versionar Apple ID, endereços de e-mail pessoais, perfis de provisionamento (`.mobileprovision`), certificados, capturas de tela reais do app Saúde ou qualquer dado pessoal.

## Artefatos do CI (GitHub Actions)

1. **`unit-tests`:** executa `BiometricEnginesTests` + `JournalStoreTests` no Simulador iOS (log `unit-tests-log-A4` em falha).
2. **`VitalPulse-A4`:** contém `VitalPulse-A4.ipa` compilado em Release sem assinatura com entitlement `com.apple.developer.healthkit` injetado e auditado via `ldid -e`.
3. **`VitalPulse-A4-Screenshots`:** contém 7 capturas automáticas em `-useMockData` (5 abas em modo claro + `dark_vitals.png` e `dark_journal.png`).
