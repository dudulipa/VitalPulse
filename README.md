# VitalPulse

App iOS em Swift/SwiftUI que lê seus dados do Apple HealthKit **localmente no iPhone** e os transforma em métricas de recuperação, sono, estresse e treino, com um assistente de IA que responde perguntas sobre esses dados (rodando no próprio aparelho ou, se você quiser, na nuvem). Um app nativo para Apple Watch mostra o resumo do dia no pulso e envia o check-in de volta ao iPhone.

O app é compilado na nuvem pelo GitHub Actions, sem precisar de um Mac, e pode ser instalado com um Apple ID gratuito.

> **Aviso:** o VitalPulse é um projeto pessoal e educacional. As métricas são estimativas e não substituem orientação médica.

## Funcionalidades

O app (Mobile v4) tem 4 abas na barra nativa do iOS 26, com Liquid Glass, que se recolhe ao rolar a tela. Tocar em qualquer métrica abre o **histórico de 7, 30 e 90 dias** dela.

| Aba | O que mostra |
|-----|--------------|
| **Hoje** | Seletor de data, saudação do treinador do tema (tocar abre o assistente), **Bateria** em número grande, blocos de Esforço, Sono e Stress, **Análise do dia** da IA, **Metas** (Sono, Passos, Calorias Ativas e Treino) e o **Monitor de Saúde**: grade 2x3 com VFC, FC de repouso, Frequência Respiratória, SpO2, Temperatura do pulso e Sono, cada um com uma barra vertical da sua faixa pessoal de 60 dias. Quando o Radar Fisiológico dispara, aparece um aviso discreto e recolhível. |
| **Biologia** | **Idade Biológica** estimada no aparelho, em número grande dentro do arco do tema, com o Ritmo de Envelhecimento (*Pace of Aging*), os fatores em barras que apontam para "mais jovem" ou "mais velho" e uma visão geral com tendência e 3 pilares (Sono, Cardiorrespiratório e Atividade/Força). A calibração com exames de sangue (PhenoAge) é opcional. |
| **Stress** | Cenário e personagem que mudam conforme a zona do momento (Ótimo 0–25, Normal 26–50, Atenção 51–75 e Sobrecarga 76–100), em pixel art só no tema 8-Bit. Abaixo, blocos com Mínimo, Atual e Pico, a distribuição dos níveis na semana, a matriz semanal 7×12 em blocos de 2 horas com carinhas, os horários mais estressantes e a curva detalhada de 24h. |
| **Atividade** | O **Coach** na academia do tema, com um balão que traz o resumo dos últimos 7 dias escrito pela IA ativa (local ou nuvem); tocar no balão abre o chat já com esse contexto. Depois, filtro de período (7, 30, 90 dias, Tudo), 3 blocos de resumo e a lista de treinos. O detalhe de treino tem mapa GPS em destaque (MapKit), zonas cardíacas Z1–Z5, TRIMP, baseline por esporte e recuperação cardíaca de 1 minuto. |

As quatro abas e o detalhe da Bateria seguem o mesmo desenho, a **Cena viva** (`Phone/Theme/LiveScene.swift` e `Phone/Components/LiveSceneViews.swift`): cenário do tema em tela cheia, personagem, número gigante e blocos coloridos por cima. Cada tela tinge o tema com a cor dela.

Também no app:

- **Bateria Corporal:** tocar no número da aba Hoje abre o detalhe com a curva de energia do dia (sono, treinos e cochilos marcados) e a timeline de eventos.
- **Status do dia:** botão no topo das abas para marcar Ativo, Doente, Lesionado ou Em Pausa, por hoje ou até uma data. O assistente de IA leva esse status em conta.
- **Chat IA:** a saudação e a Análise do dia, na aba Hoje, e o balão do Coach, na aba Atividade, abrem o chat sobre seus dados (veja abaixo).
- **Journal:** fica em Perfil, com o **Índice de Hooper** (fadiga, estresse, dor muscular e qualidade do sono, de 1 a 7), check-in por tags, nota do dia e backup/restauração em JSON.
- **Saída explicável:** as métricas mostram as entradas usadas, a confiança do sinal (alta, média, baixa ou calibrando) e os fatores que mais pesaram no dia (por exemplo, `Sono +62`, `Treino -24`).
- **Ícones próprios:** 78 ícones originais no estilo *vitalpulse-solid* (fonte em [`Design/Icons/`](Design/Icons/README.md)). A barra de abas nativa usa SF Symbols.
- **8 temas**, escolhidos em Perfil > Aparência (veja abaixo).
- Dynamic Type e VoiceOver.
- **Tela de conferência** dos dados brutos do HealthKit, para auditar o que o app leu.

### Temas

A galeria em Perfil > Aparência tem 8 temas, e a troca vale na hora para o app inteiro e para o Apple Watch.

| Grupo | Tema | Estilo |
|-------|------|--------|
| **Clássicos** | Claro | Branco suave |
| | Escuro | Cinza grafite |
| | Mega Escuro | Preto profundo |
| **Signature Skins** | 8-Bit | Dark RPG: fonte Silkscreen, sombras duras, blocos de HP, gráficos em degrau e sons chiptune opcionais (desligados por padrão, respeitam o modo silencioso). |
| | Pit Wall F1 | Telemetria de Fórmula 1. |
| | Solarpunk | Estufa Bio-Lab, com personagens botânicos. |
| | Art Déco 1920 | Ouro e obsidiana, com leque solar. |
| | Califórnia Surf 70 | Pôr do sol de 1970. |

Cada Signature Skin traz os próprios personagens das abas Stress e Atividade, ícones, cenários e visual do Watch de 42 mm. O `ThemeAssetResolver` escolhe qual imagem usar em cada tema, e o arco da Idade Biológica tem o mesmo tamanho e a mesma leitura nos 8 temas.

### Idade Biológica

O `BiologicalAgeEngine` estima a idade biológica como indicador de bem-estar, sem diagnóstico. Ele converte cada fator (sono, exercício, passos, força, VFC, FC de repouso, VO2 máx. e massa magra) em risco relativo pela transformação de Gompertz, usa a equação NTNU/HUNT para o condicionamento cardiorrespiratório e olha janelas de 90 a 180 dias, com os últimos 30 dias para o Ritmo de Envelhecimento. Quem quiser pode informar 9 exames de rotina (em unidades brasileiras) para calibrar com o PhenoAge de Levine (2018). A metodologia completa aparece numa folha dentro da aba Biologia.

### Apple Watch (VitalPulseWatch)

App nativo de watchOS 11+, embutido no app do iPhone, com fundo OLED e otimizado para a caixa de 42 mm. São 3 páginas verticais, uma por giro da Digital Crown:

1. **Energia**: o treinador do tema no cenário dele, a Bateria Corporal, o Esforço e o Sono.
2. **Stress**: o mascote no cenário da zona do momento, com média e pico do dia.
3. **Sinais**: os 6 sinais num só gráfico, sobre a sua faixa pessoal. Tocar numa coluna mostra o valor, e tocar no card abre o histórico de 14 dias.

O "+" no topo abre o Check-in. A Bateria (com a curva do dia e o botão de sincronizar) e o Stress têm tela de detalhe.

O check-in rápido envia tags e o Índice de Hooper (1–7) para o Journal do iPhone. O selo "Calibrando X/14d" aparece enquanto os baselines se formam. O Watch segue o tema escolhido no iPhone, inclusive as Signature Skins.

O **cartão da Pilha Inteligente** (`WatchWidgets/`) mostra a Bateria Corporal, o stress e a hora do dado, com o personagem e o cenário mudando conforme a leitura e o tema. Tocar nele abre o app. Sem dado de hoje, ele vira um atalho com o treinador do tema.

O Watch não lê o HealthKit nem calcula nada: o iPhone envia um resumo pronto (`WatchSyncSnapshot`) por WatchConnectivity, e o Watch guarda o último recebido. O check-in vai na hora quando o iPhone está ao alcance e, se não estiver, entra numa fila ("Na fila para o iPhone") e é mesclado no Journal sem apagar a nota nem as sensações do dia.

### Dados lidos do HealthKit

Passos, calorias ativas e basais, tempo de exercício, frequência cardíaca (em blocos de 5 minutos), FC de repouso, VFC (SDNN), SpO2, VO2 máx., massa magra, circunferência da cintura, séries de batimentos (intervalos R-R, para calcular o RMSSD), frequência respiratória, temperatura do pulso durante o sono, recuperação cardíaca de 1 minuto, sono (janela 18h→14h, com prioridade para o Apple Watch), treinos, rotas GPS, sexo biológico e data de nascimento (usados para os valores de referência iniciais, a FC máxima e a Idade Biológica; dá para informá-los em Perfil se faltarem no app Saúde). O acesso é **somente leitura**: o app não grava nada no app Saúde.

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

O assistente responde perguntas sobre os dados **agregados** do app. Antes de cada pergunta, o `HealthContextBuilder` monta um resumo em texto (status do dia, prontidão, Bateria Corporal com confiança e fatores do dia, sono, VFC, fadiga, estresse, Radar 2x2, treinos e Journal com o Índice de Hooper) no escopo de 7, 30 ou 90 dias. O assistente é instruído a explicar os números já calculados pelo app, sem recalcular a bateria nem dar diagnóstico. **Coordenadas GPS nunca entram no contexto.**

Há dois modos, escolhidos em Perfil > Assistente IA:

1. **Local (padrão):** modelos open source rodando 100% no iPhone via [Apple MLX](https://github.com/ml-explore/mlx-swift-lm). O modelo é baixado uma vez do Hugging Face e a memória é liberada ao fechar o chat.
   - Qwen3 1.7B (~1 GB): leve e rápido, padrão.
   - Qwen3 4B (~2,3 GB): mais inteligente, precisa de iPhone com 8 GB de RAM.
   - LFM2.5 2.6B (~1,5 GB): mais cuidadoso, mais lento.
2. **Nuvem (opcional):** qualquer API compatível com OpenAI (`POST <baseURL>/chat/completions`), com presets para NVIDIA NIM e OpenRouter. A API Key fica só no Keychain do iOS. Se a internet cair ou a requisição expirar, o app pode responder offline com o Qwen 1.7B local.

Cada resposta mostra um selo com o modelo que respondeu.

## Arquitetura

```
Phone/       Código exclusivo do iOS: Views, Components, Theme, State, Utils, Sync, Audio (chiptune) e Assistant (MLX)
Watch/       App do Apple Watch: páginas, WatchTheme e WatchSyncManager
Shared/      Camada pura: Models, Engines, Cache, Journal, Agent e fontes de dados (HealthKit e mock)
Tests/       Suíte XCTest VitalPulseTests (iPhone)
WatchWidgets/  Cartão da Pilha Inteligente (extensão WidgetKit do relógio)
WatchTests/  Suíte XCTest VitalPulseWatchTests
Design/      Fonte e gerador da biblioteca de ícones
```

- `Shared/` importa apenas `Foundation`, `HealthKit` e `CoreLocation` (sem UIKit, SwiftUI, Charts ou MapKit) e é compilado também no target do Watch. O MLX entra só no iPhone.
- A sincronização fica em `Phone/Sync/PhoneWatchSyncManager.swift` (publica o snapshot e recebe o check-in) e `Watch/Sync/WatchSyncManager.swift`.
- Os motores em `Shared/Engines/` são funções puras e testáveis: `RMSSDEngine`, `BaselineEngine`, `StressEngine`, `BodyBatteryEngine`, `SleepScoreEngine`, `FatigueEngine`, `PhysiologicalRadarEngine`, `BiologicalAgeEngine`, `ReadinessEngine`, `ActivityEngine`, `HistoryEngine`, `StressAnalyticsEngine` e `ChartSeriesBuilder`, orquestrados pelo `BiometricPipeline`.
- `HealthDataSource` tem duas implementações: `HealthKitDataSource` (dados reais) e `MockDataSource` (dados de exemplo, ativados com o argumento `-useMockData`).
- O cache diário guarda até 60 dias de resumos biométricos no aparelho (pode ser limpo em Perfil > Fonte de Dados & Cache).
- Estado reativo com `@Observable` em `Phone/State/AppState.swift`.
- Os temas ficam em `Phone/Theme/` (`Theme.swift` com o `AppThemeMode` e um arquivo por Signature Skin), e as imagens de cada tema em `Phone/Assets.xcassets/` (por exemplo `PixelTheme`, `PitWallTheme`, `StressBackgrounds` e `ActivityCoach`). A fonte Silkscreen do tema 8-Bit está em `Phone/Resources/Fonts/`.
- O resumo semanal do Coach é feito pelo `WeeklyActivityCoachSummaryService`, que guarda o texto em cache e tem uma resposta pronta caso a IA não responda.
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
- `-appTheme <light|darkGray|megaDark|eightBit|pitWall|solarpunk|artDeco|californiaSurf>`: tema inicial.
- `-stressMockZone <great|normal|payAttention|overload>`: força a zona do palco da aba Stress.
- `-initialTab <home|biology|stress|activity>`, `-biologySection <seção>`, `-openHistoryMetric <métrica>`, `-openBatteryDetail`, `-openAIChat`, `-openActivityStatusSheet`, `-openDatePickerSheet`, `-openFirstWorkoutDetail`, `-homeScrollToMonitor`, `-stressScrollToMatrix` e `-activityScrollToList`.
- No Watch (com `-useMockData`): `-watchScreen <dashboard|monitor|history_sleep|stress_detail|checkin|battery_detail>`, `-watchInitialPage <0–2>`, `-watchMockBattery <0–100>`, `-watchMockStress <0–100>`, `-watchMockEdgeState <calibrating|disconnected|waiting>`, `-watchScrollTo <seção>` e `-watchDynamicType <tamanho>`.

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
2. **`build-ipa`:** gera o `.ipa` em Release sem assinatura, confere que o app do Watch está embutido, assina com `ldid` primeiro o cartão da Pilha, depois o Watch e o iPhone (com o entitlement `com.apple.developer.healthkit`), audita os entitlements e publica o artefato `VitalPulse-Watch`.
3. **`simulator-screenshots`:** depois dos testes, captura as telas do iPhone (incluindo os cenários da aba Stress, o palco do Coach e os temas) e do Watch de 42 mm com dados de exemplo (artefato `VitalPulse-Watch-Screenshots`).

## Privacidade

- Os dados do app Saúde são lidos e processados **no próprio iPhone**. O app não tem servidor próprio.
- Cache diário, Journal e configurações ficam guardados localmente no aparelho. A API Key fica no Keychain (`kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`).
- No **modo Local** do assistente, nenhum dado de saúde sai do iPhone. A internet só é usada para baixar o modelo.
- No **modo Nuvem**, o resumo de contexto (métricas agregadas, treinos resumidos, o Índice de Hooper e as tags e notas do Journal) é enviado ao provedor que você configurou, sujeito à política de privacidade dele. O resumo semanal do Coach usa o mesmo modo escolhido. Coordenadas GPS nunca são enviadas.

> **Regra de zero dados pessoais:** este repositório é **público**. Nunca versione Apple ID, e-mails pessoais, perfis de provisionamento (`.mobileprovision`), certificados, chaves de API, capturas de tela reais do app Saúde ou qualquer dado pessoal.

## Roadmap

O histórico das fases e os próximos passos estão em [`ROADMAP.md`](ROADMAP.md).
