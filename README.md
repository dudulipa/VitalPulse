# VitalPulse

App iOS em Swift/SwiftUI que lê seus dados do Apple HealthKit **localmente no iPhone** e os transforma em métricas de recuperação, sono, estresse e treino, com um assistente de IA que responde perguntas sobre esses dados (rodando no próprio aparelho ou, se você quiser, na nuvem).

O app é compilado na nuvem pelo GitHub Actions, sem precisar de um Mac, e pode ser instalado com um Apple ID gratuito.

> **Aviso:** o VitalPulse é um projeto pessoal e educacional. As métricas são estimativas e não substituem orientação médica.

## Funcionalidades

O app tem um cabeçalho global com a **Bateria Corporal** (arco de ~235° que acompanha o scroll) e um dock com 5 abas. Tocar em qualquer card abre o **histórico de 7, 30 e 90 dias** daquela métrica.

| Aba | O que mostra |
|-----|--------------|
| **Vitals** | Grade de cards com Sono, VFC (SDNN), FC de sono, Respiração, Temperatura do pulso e Fadiga, cada um com cápsula vertical comparando o valor ao seu baseline de 30 dias. |
| **Journal** | Resumo do dia (Sono, Passos, Calorias Ativas, Treino) com anéis de meta, check-in rápido por tags, nota do dia e backup/restauração em JSON. |
| **Timeline** | Gráficos interativos de 24h (00h–24h) em Swift Charts, com inspeção por toque e arrasto. |
| **Stress** | Curva de estresse de 24h, 4 personagens de humor, matriz semanal 7×12, gráfico de rosca e os horários mais estressantes. |
| **Activity** | Treinos com filtro de período (7, 30, 90 dias, Tudo), mapa GPS (MapKit), zonas cardíacas Z1–Z5, baseline por esporte e recuperação cardíaca de 1 minuto. |

Também no app:

- **Readiness:** tocar na Bateria Corporal abre a folha de prontidão do dia (`ReadinessEngine`).
- **Assistente de IA:** o botão ✨ no cabeçalho abre um chat sobre seus dados (veja abaixo).
- **Ícones próprios:** 78 ícones originais no estilo *vitalpulse-solid* substituem todos os SF Symbols (fonte em [`Design/Icons/`](Design/Icons/README.md)).
- **Liquid Glass**, modo claro e escuro, Dynamic Type, VoiceOver e paisagem.
- **Tela de conferência** dos dados brutos do HealthKit, para auditar o que o app leu.

### Dados lidos do HealthKit

Passos, calorias ativas e basais, frequência cardíaca, FC de repouso, VFC (SDNN), frequência respiratória, temperatura do pulso durante o sono, recuperação cardíaca de 1 minuto, sono (janela 18h→14h, com prioridade para o Apple Watch), treinos e rotas GPS. O acesso é **somente leitura**.

### Como as métricas são calculadas

Todas as fórmulas estão documentadas em [`Formulas.md`](Formulas.md): baselines móveis de 30 dias e calibração, Sleep Score (0–100), Fadiga/ATL e CTL, curva de estresse 24h, Bateria Corporal (Charged, Drained, Left), zonas cardíacas, baseline por esporte, recuperação cardíaca e regra de tendência dos históricos.

## Assistente de IA

O assistente responde perguntas sobre os dados **agregados** do app. Antes de cada pergunta, o `HealthContextBuilder` monta um resumo em texto (prontidão, bateria, sono, VFC, fadiga, estresse, treinos e Journal) no escopo de 7, 30 ou 90 dias. **Coordenadas GPS nunca entram no contexto.**

Há dois modos, escolhidos em Perfil > Assistente IA:

1. **Local (padrão):** modelos open source rodando 100% no iPhone via [Apple MLX](https://github.com/ml-explore/mlx-swift-lm). O modelo é baixado uma vez do Hugging Face e a memória é liberada ao fechar o chat.
   - Qwen3 1.7B (~1 GB): leve e rápido, padrão.
   - Qwen3 4B (~2,3 GB): mais inteligente, precisa de iPhone com 8 GB de RAM.
   - LFM2.5 2.6B (~1,5 GB): mais cuidadoso, mais lento.
2. **Nuvem (opcional):** qualquer API compatível com OpenAI (`POST <baseURL>/chat/completions`), com presets para NVIDIA NIM e OpenRouter. A API Key fica só no Keychain do iOS. Se a internet cair ou a requisição expirar, o app pode responder offline com o Qwen 1.7B local.

Cada resposta mostra um selo com o modelo que respondeu.

## Arquitetura

```
Phone/     Código exclusivo do iOS: Views, Components, Theme, State, Utils e Assistant (MLX)
Shared/    Camada pura: Models, Engines, Cache, Journal, Agent e fontes de dados (HealthKit e mock)
Tests/     Suíte XCTest VitalPulseTests
Design/    Fonte e gerador da biblioteca de ícones
```

- `Shared/` importa apenas `Foundation`, `HealthKit` e `CoreLocation` (sem UIKit, SwiftUI, Charts ou MapKit), para poder ser reaproveitado em um app de Apple Watch.
- Os motores em `Shared/Engines/` são funções puras e testáveis: `BaselineEngine`, `SleepScoreEngine`, `FatigueEngine`, `StressEngine`, `BodyBatteryEngine`, `ReadinessEngine`, `ActivityEngine`, `HistoryEngine`, `StressAnalyticsEngine` e `ChartSeriesBuilder`.
- `HealthDataSource` tem duas implementações: `HealthKitDataSource` (dados reais) e `MockDataSource` (dados de exemplo, ativados com o argumento `-useMockData`).
- Estado reativo com `@Observable` em `Phone/State/AppState.swift`.
- O projeto Xcode é gerado pelo [XcodeGen](https://github.com/yonaskolb/XcodeGen) a partir do `project.yml`. O `.xcodeproj` não é versionado.

## Como compilar e instalar

### Pelo GitHub Actions (sem Mac)

1. Faça push na `main` ou rode o workflow manualmente em **Actions > Build VitalPulse**.
2. Baixe o artefato `VitalPulse-A10`, que contém o `VitalPulse-A10.ipa` sem assinatura.
3. Instale no iPhone com um Apple ID gratuito usando xtool, Sideloadly ou AltStore. Com Apple ID gratuito, o app precisa ser reinstalado a cada 7 dias.

### Em um Mac

Requisitos: Xcode 26 (o CI usa o 26.6) e iOS 17.0 ou mais novo no aparelho.

```bash
brew install xcodegen
xcodegen generate
open VitalPulse.xcodeproj
```

Para testar sem dados reais, adicione `-useMockData` nos argumentos de execução do esquema. Outros argumentos úteis: `-initialTab <vitals|journal|timeline|stress|activity>`, `-openHistoryMetric <métrica>`, `-openFirstWorkoutDetail` e `-openReadinessSheet`.

Para rodar os testes:

```bash
xcodebuild test -project VitalPulse.xcodeproj -scheme VitalPulse \
  -skipMacroValidation -skipPackagePluginValidation \
  -destination 'platform=iOS Simulator,name=<nome do iPhone no Simulador>'
```

## CI (GitHub Actions)

O workflow [`build.yml`](.github/workflows/build.yml) roda a cada push na `main` em `macos-26` e tem 3 jobs:

1. **`unit-tests`:** roda a suíte `VitalPulseTests` no Simulador (log `unit-tests-log-A10` em caso de falha).
2. **`build-ipa`:** gera o `.ipa` em Release sem assinatura, injeta o entitlement `com.apple.developer.healthkit` com `ldid` e publica o artefato `VitalPulse-A10`.
3. **`simulator-screenshots`:** depois dos testes, captura 7 telas com dados de exemplo em modo claro e escuro (artefato `VitalPulse-A10-Screenshots`).

## Privacidade

- Os dados do app Saúde são lidos e processados **no próprio iPhone**. O app não tem servidor próprio.
- Cache diário, Journal e configurações ficam guardados localmente no aparelho. A API Key fica no Keychain (`kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`).
- No **modo Local** do assistente, nenhum dado de saúde sai do iPhone. A internet só é usada para baixar o modelo.
- No **modo Nuvem**, o resumo de contexto (métricas agregadas, treinos resumidos e as tags e notas do Journal) é enviado ao provedor que você configurou, sujeito à política de privacidade dele. Coordenadas GPS nunca são enviadas.

> **Regra de zero dados pessoais:** este repositório é **público**. Nunca versione Apple ID, e-mails pessoais, perfis de provisionamento (`.mobileprovision`), certificados, chaves de API, capturas de tela reais do app Saúde ou qualquer dado pessoal.

## Roadmap

O histórico das fases e os próximos passos estão em [`ROADMAP.md`](ROADMAP.md).
