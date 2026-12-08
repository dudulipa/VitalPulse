# VitalPulse

App iOS em Swift/SwiftUI que lê seus dados do Apple HealthKit **localmente no iPhone** e os transforma em métricas de recuperação, sono, estresse e treino, com um assistente de IA que responde perguntas sobre esses dados (rodando no próprio aparelho ou, se você quiser, na nuvem). Um app nativo para Apple Watch mostra o resumo do dia no pulso e envia o check-in de volta ao iPhone.

O app é compilado na nuvem pelo GitHub Actions, sem precisar de um Mac, e pode ser instalado com um Apple ID gratuito.

> **Aviso:** o VitalPulse é um projeto pessoal e educacional. As métricas são estimativas e não substituem orientação médica.

## Funcionalidades

O app tem um cabeçalho global com a **Bateria Corporal** (arco preenchido de ~235° que acompanha o scroll) e 5 abas. No iOS 26 a barra de abas é a nativa, com Liquid Glass, e se recolhe ao rolar a tela. Tocar em qualquer card abre o **histórico de 7, 30 e 90 dias** daquela métrica.

| Aba | O que mostra |
|-----|--------------|
| **Vitals** | Cards de Sono, Fadiga, VFC (SDNN), FC de sono, Respiração e Temperatura do pulso, em grade ou lista compacta, cada um com cápsula vertical comparando o valor ao seu baseline de 60 dias. Quando o Radar Fisiológico dispara, aparece um aviso discreto e recolhível. |
| **Journal** | Resumo do dia (Sono, Passos, Calorias Ativas, Treino) com anéis de meta, **Índice de Hooper** (fadiga, estresse, dor muscular e qualidade do sono, de 1 a 7), check-in rápido por tags, nota do dia e backup/restauração em JSON. |
| **Timeline** | Gráficos interativos de 24h (00h–24h) em Swift Charts, com inspeção por toque e arrasto. |
| **Stress** | Curva de estresse de 24h, 4 personagens de humor, matriz semanal 7×12, gráfico de rosca e os horários mais estressantes. |
| **Activity** | Treinos com filtro de período (7, 30, 90 dias, Tudo) e detalhe de treino com mapa GPS em destaque (MapKit), zonas cardíacas Z1–Z5, TRIMP, baseline por esporte e recuperação cardíaca de 1 minuto. |

Também no app:

- **Readiness:** tocar na Bateria Corporal abre a folha de prontidão do dia (`ReadinessEngine`).
- **Assistente de IA:** o botão ✨ no cabeçalho abre um chat sobre seus dados (veja abaixo).
- **Saída explicável:** cada card mostra as entradas usadas, a confiança do sinal (alta, média, baixa ou calibrando) e os 3 fatores que mais pesaram no dia (por exemplo, `Sono +62`, `Treino -24`).
- **Ícones próprios:** 78 ícones originais no estilo *vitalpulse-solid* usados nas telas e cards (fonte em [`Design/Icons/`](Design/Icons/README.md)). A barra de abas nativa do iOS 26 usa SF Symbols.
- **3 temas:** Claro (branco suave), Escuro (cinza grafite) e Mega Escuro (preto profundo), escolhidos em Perfil > Aparência, com Liquid Glass nativo no iOS 26.
- Dynamic Type, VoiceOver e paisagem.
- **Tela de conferência** dos dados brutos do HealthKit, para auditar o que o app leu.

### Apple Watch (VitalPulseWatch)

App nativo de watchOS 11+, embutido no app do iPhone, com 4 páginas verticais e tema OLED pensado para telas de 42, 46 e 49 mm:

1. **Bateria:** anel da Bateria Corporal com os fatores do dia e o selo "Calibrando X/14d" enquanto os baselines se formam.
2. **Vitals e Radar:** grade 2x2 com os principais sinais vitais e o Radar 2x2 (vira 1x4 com fontes grandes).
3. **Stress:** curva de estresse de 24h.
4. **Check-in:** tags rápidas e Índice de Hooper (1–7) com háptico, salvos no Journal do iPhone.

O Watch não lê o HealthKit nem calcula nada: o iPhone envia um resumo pronto (`WatchSyncSnapshot`, menos de 32 KB) por WatchConnectivity, e o Watch guarda o último recebido. O check-in vai na hora quando o iPhone está ao alcance e, se não estiver, entra numa fila ("Na fila para o iPhone") e é mesclado no Journal sem apagar a nota nem as sensações do dia.

### Dados lidos do HealthKit

Passos, calorias ativas e basais, frequência cardíaca (em blocos de 5 minutos), FC de repouso, VFC (SDNN), séries de batimentos (intervalos R-R, para calcular o RMSSD), frequência respiratória, temperatura do pulso durante o sono, recuperação cardíaca de 1 minuto, sono (janela 18h→14h, com prioridade para o Apple Watch), treinos, rotas GPS, sexo biológico e data de nascimento (usados para os valores de referência iniciais e a FC máxima). O acesso é **somente leitura**: o app não grava nada no app Saúde.

### Como as métricas são calculadas

Desde os **Motores v3**, os cálculos seguem uma arquitetura de 5 camadas, documentada fórmula a fórmula em [`Formulas.md`](Formulas.md):

1. **Ingestão:** leitura do HealthKit em blocos de 5 minutos, sono mesclado sem contar o tempo "na cama" e séries de batimentos.
2. **Qualidade do sinal (`RMSSDEngine`):** filtro de Lipponen-Tarvainen corrige batimentos ectópicos, omitidos e extras e calcula a VFC (RMSSD). Se mais de 25% dos batimentos forem artefatos, a leitura é descartada. RMSSD e SDNN nunca se misturam.
3. **Baselines (`BaselineEngine`):** janelas de 7 e 60 dias. Nos primeiros 29 dias, um arranque bayesiano combina suas noites com valores de referência por idade e sexo (coorte Lifelines). Também detecta saturação parassimpática em quem tem FC de repouso muito baixa.
4. **Núcleo fisiológico:**
   - **Stress** a cada 5 minutos, descontando a FC explicada pelos passos e a recuperação pós-treino (EPOC).
   - **Bateria Corporal** (escala 5–100) no modelo *Stock-and-Flow*: recarga no sono, gasto por vigília, estresse e treino (TRIMP), ajustada pelo sistema nervoso autônomo, pelo condicionamento e pelo ritmo circadiano. A micro-recarga em repouso acordado é opcional, em Perfil.
   - **Sleep Score** (0–100) com 5 pilares: duração, eficiência, estágios, *Recovery Index* e regularidade do horário.
   - **Fadiga** com TRIMP de Banister bloco a bloco, carga neuromuscular para musculação/HIIT e médias ATL (7d) e CTL (28d).
5. **Saída explicável (`PhysiologicalRadarEngine` e `HealthContextBuilder`):** confiança do sinal, principais fatores do dia e o **Radar 2x2**, que só avisa quando 2 ou mais marcadores noturnos (FC, VFC, temperatura, respiração) saem da faixa por 2 noites seguidas. O aviso é de bem-estar, nunca um diagnóstico.

Zonas cardíacas, baseline por esporte, recuperação cardíaca e a regra dos históricos (dias sem leitura ficam como "Sem dados", nunca zero) também estão em `Formulas.md`.

Os números são aproximações próprias baseadas em literatura pública e não tentam replicar Whoop, Garmin, Oura ou Apple.

## Assistente de IA

O assistente responde perguntas sobre os dados **agregados** do app. Antes de cada pergunta, o `HealthContextBuilder` monta um resumo em texto (prontidão, Bateria Corporal com confiança e fatores do dia, sono, VFC, fadiga, estresse, Radar 2x2, treinos e Journal com o Índice de Hooper) no escopo de 7, 30 ou 90 dias. O assistente é instruído a explicar os números já calculados pelo app, sem recalcular a bateria nem dar diagnóstico. **Coordenadas GPS nunca entram no contexto.**

Há dois modos, escolhidos em Perfil > Assistente IA:

1. **Local (padrão):** modelos open source rodando 100% no iPhone via [Apple MLX](https://github.com/ml-explore/mlx-swift-lm). O modelo é baixado uma vez do Hugging Face e a memória é liberada ao fechar o chat.
   - Qwen3 1.7B (~1 GB): leve e rápido, padrão.
   - Qwen3 4B (~2,3 GB): mais inteligente, precisa de iPhone com 8 GB de RAM.
   - LFM2.5 2.6B (~1,5 GB): mais cuidadoso, mais lento.
2. **Nuvem (opcional):** qualquer API compatível com OpenAI (`POST <baseURL>/chat/completions`), com presets para NVIDIA NIM e OpenRouter. A API Key fica só no Keychain do iOS. Se a internet cair ou a requisição expirar, o app pode responder offline com o Qwen 1.7B local.

Cada resposta mostra um selo com o modelo que respondeu.

## Arquitetura

```
Phone/       Código exclusivo do iOS: Views, Components, Theme, State, Utils, Sync e Assistant (MLX)
Watch/       App do Apple Watch: páginas, WatchTheme e WatchSyncManager
Shared/      Camada pura: Models, Engines, Cache, Journal, Agent e fontes de dados (HealthKit e mock)
Tests/       Suíte XCTest VitalPulseTests (iPhone)
WatchTests/  Suíte XCTest VitalPulseWatchTests
Design/      Fonte e gerador da biblioteca de ícones
```

- `Shared/` importa apenas `Foundation`, `HealthKit` e `CoreLocation` (sem UIKit, SwiftUI, Charts ou MapKit) e é compilado também no target do Watch. O MLX entra só no iPhone.
- A sincronização fica em `Phone/Sync/PhoneWatchSyncManager.swift` (publica o snapshot e recebe o check-in) e `Watch/Sync/WatchSyncManager.swift`.
- Os motores em `Shared/Engines/` são funções puras e testáveis: `RMSSDEngine`, `BaselineEngine`, `StressEngine`, `BodyBatteryEngine`, `SleepScoreEngine`, `FatigueEngine`, `PhysiologicalRadarEngine`, `ReadinessEngine`, `ActivityEngine`, `HistoryEngine`, `StressAnalyticsEngine` e `ChartSeriesBuilder`, orquestrados pelo `BiometricPipeline`.
- `HealthDataSource` tem duas implementações: `HealthKitDataSource` (dados reais) e `MockDataSource` (dados de exemplo, ativados com o argumento `-useMockData`).
- O cache diário guarda até 60 dias de resumos biométricos no aparelho (pode ser limpo em Perfil > Fonte de Dados & Cache).
- Estado reativo com `@Observable` em `Phone/State/AppState.swift`.
- O projeto Xcode é gerado pelo [XcodeGen](https://github.com/yonaskolb/XcodeGen) a partir do `project.yml`. O `.xcodeproj` não é versionado.

## Como compilar e instalar

### Pelo GitHub Actions (sem Mac)

1. Faça push na `main` ou rode o workflow manualmente em **Actions > Build VitalPulse + VitalPulseWatch**.
2. Baixe o artefato `VitalPulse-Watch`, que contém o `VitalPulse-Watch.ipa` sem assinatura, com o app do Watch embutido.
3. Instale no iPhone com um Apple ID gratuito usando xtool, Sideloadly ou AltStore. Com Apple ID gratuito, o app precisa ser reinstalado a cada 7 dias.

### Em um Mac

Requisitos: Xcode 26 (o CI usa o 26.6), iOS 17.0 ou mais novo no iPhone e watchOS 11 ou mais novo no Watch.

```bash
brew install xcodegen
xcodegen generate
open VitalPulse.xcodeproj
```

Para testar sem dados reais, adicione `-useMockData` nos argumentos de execução do esquema. Outros argumentos úteis:

- `-mockScenario <normal|empty|calibrating>`: cenário dos dados de exemplo (dia normal, sem dados ou baselines ainda calibrando).
- `-appTheme <light|darkGray|megaDark>`: tema inicial.
- `-initialTab <vitals|journal|timeline|stress|activity>`, `-openHistoryMetric <métrica>`, `-openFirstWorkoutDetail` e `-openReadinessSheet`.
- No Watch (com `-useMockData`): `-watchPage <battery|vitals|stress|checkin>`, `-watchMockEdgeState <calibrating|disconnected|waiting>`, `-watchScrollTo <seção>` e `-watchDynamicType <tamanho>`.

Para rodar os testes:

```bash
xcodebuild test -project VitalPulse.xcodeproj -scheme VitalPulse \
  -skipMacroValidation -skipPackagePluginValidation \
  -destination 'platform=iOS Simulator,name=<nome do iPhone no Simulador>'

xcodebuild test -project VitalPulse.xcodeproj -scheme VitalPulseWatch \
  -skipMacroValidation -skipPackagePluginValidation \
  -destination 'platform=watchOS Simulator,name=<nome do Watch no Simulador>'
```

## CI (GitHub Actions)

O workflow [`build.yml`](.github/workflows/build.yml) roda a cada push na `main` em `macos-26` e tem 3 jobs:

1. **`unit-tests`:** cria simuladores dedicados e roda a suíte `VitalPulseTests` no iPhone (incluindo os Motores v3, a Bateria Corporal e a sincronização com o Watch) e a `VitalPulseWatchTests` no Apple Watch. Em caso de falha, publica `unit-tests-logs`.
2. **`build-ipa`:** gera o `.ipa` em Release sem assinatura, confere que o app do Watch está embutido, assina com `ldid` primeiro o Watch e depois o iPhone (com o entitlement `com.apple.developer.healthkit`), audita os entitlements e publica o artefato `VitalPulse-Watch`.
3. **`simulator-screenshots`:** depois dos testes, captura o iPhone e as 4 páginas do Watch em 42, 46 e 49 mm, incluindo fontes grandes e estados de borda (artefato `VitalPulse-Watch-Screenshots`).

## Privacidade

- Os dados do app Saúde são lidos e processados **no próprio iPhone**. O app não tem servidor próprio.
- Cache diário, Journal e configurações ficam guardados localmente no aparelho. A API Key fica no Keychain (`kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`).
- No **modo Local** do assistente, nenhum dado de saúde sai do iPhone. A internet só é usada para baixar o modelo.
- No **modo Nuvem**, o resumo de contexto (métricas agregadas, treinos resumidos, o Índice de Hooper e as tags e notas do Journal) é enviado ao provedor que você configurou, sujeito à política de privacidade dele. Coordenadas GPS nunca são enviadas.

> **Regra de zero dados pessoais:** este repositório é **público**. Nunca versione Apple ID, e-mails pessoais, perfis de provisionamento (`.mobileprovision`), certificados, chaves de API, capturas de tela reais do app Saúde ou qualquer dado pessoal.

## Roadmap

O histórico das fases e os próximos passos estão em [`ROADMAP.md`](ROADMAP.md).
