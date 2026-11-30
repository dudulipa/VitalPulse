# VitalPulse

Aplicativo iOS (Swift / SwiftUI) focado em leitura local de métricas de atividade e recuperação a partir do Apple HealthKit, compilado em nuvem via GitHub Actions (sem Mac local) para instalação via Sideloadly ou AltStore com Apple ID gratuito.

## Fase A0 — Viabilidade do HealthKit (iPhone-only)

Esta fase valida, em dispositivo real com sideload gratuito:

1. Compilação iOS (`iOS 17.0+`) via `xcodegen` + `xcodebuild archive` sem assinatura no GitHub Actions (`macos-26` + Xcode 26.6).
2. Injeção de entitlement mínimo de HealthKit (`com.apple.developer.healthkit`) via `ldid` e empacotamento em `VitalPulse-A0.ipa`.
3. Execução do app instalado no iPhone, solicitação de permissão de leitura do tipo `HKQuantityType(.stepCount)` e leitura agregada de passos do dia via `HKStatisticsQuery` com `.cumulativeSum`.
4. Persistência local via `UserDefaults.standard` para validar continuidade entre sessões e re-assinaturas.

### Arquitetura preparada para a Fase B (Apple Watch)

- `Phone/`: arquivos exclusivos de iOS (`SwiftUI`, assets, `Info.plist`, entitlements).
- `Shared/`: camada pura de dados e persistência, importando **exclusivamente** `Foundation` e `HealthKit` (sem `UIKit`, `SwiftUI`, `Charts` ou `MapKit`), pronta para ser compartilhada com um futuro target `watchOS`.

### Escopo deliberadamente excluído na Fase A0

- Sem `com.apple.developer.healthkit.background-delivery` (Background Delivery).
- Sem `App Groups`.
- Sem target `watchOS` ainda.

## Política de Privacidade e Repositório Público

> **Regra de Zero Dados Pessoais:** Este repositório é **público**. É estritamente proibido versionar Apple ID, endereços de e-mail pessoais, perfis de provisionamento (`.mobileprovision`), certificados, capturas de tela pessoais ou qualquer dado real de saúde.

## Como compilar e baixar o `.ipa`

1. Faça push para a branch `main` ou dispare manualmente o workflow **Build VitalPulse (Fase A0)** em **Actions** no GitHub.
2. Após a conclusão com sucesso, baixe o artefato **`VitalPulse-A0`** contendo `VitalPulse-A0.ipa`.
3. Instale o `VitalPulse-A0.ipa` no iPhone utilizando Sideloadly ou AltStore.

### Modo Mock (testes sem HealthKit)

- No app, toque em **Alternar Real / Mock** para alternar em tempo de execução entre `HealthKitDataSource` e `MockDataSource` (`6.420` passos sintéticos).
- Também é possível iniciar diretamente em modo mock passando o argumento de lançamento `-useMockData`.
