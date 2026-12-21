# Roadmap do VitalPulse

Fases concluídas, na ordem em que foram entregues, e próximos passos propostos.

## Concluído

### Fase A: app de iPhone

| Fase | Data | Entrega |
|------|------|---------|
| **A0** | 30/11/2026 | Viabilidade do HealthKit só no iPhone: leitura de passos, persistência local e IPA com o entitlement do HealthKit preservado. |
| **A1** | 30/11/2026 | Sistema de design (`Theme.swift`), estado reativo com `@Observable`, cabeçalho global, dock de 5 abas e screenshots automáticos no Simulador. |
| **A2** | 30/11/2026 | Leitura bruta dos 12 tipos do HealthKit (sono 18h→14h com prioridade do Apple Watch, rotas GPS) e tela de conferência dos dados. |
| **A3** | 30/11/2026 | Motores biométricos puros em `Shared/Engines/`, [`Formulas.md`](Formulas.md), cache diário versionado e testes XCTest. |
| **A4** | 30/11/2026 | Abas Vitals e Journal, metas pessoais, tags manuais e backup em JSON. |
| **A5** | 30/11/2026 | Abas Timeline e Stress com gráficos de 24h em Swift Charts e inspeção por toque. |
| **A6** | 30/11/2026 | Aba Activity: filtro de período, mapa GPS, zonas Z1–Z5, baseline por esporte e recuperação cardíaca. |
| **A7** | 30/11/2026 | Histórico universal de 7, 30 e 90 dias em todos os cards, com cache v2. |
| **A8, rodada 1** | 30/11/2026 | Polimento visual, estados de carregamento/vazio/erro, acessibilidade, concorrência e pull-to-refresh. |
| **A9** | 30/11 e 01/12/2026 | Liquid Glass, arco da Bateria Corporal com folha de Readiness, nova aba Stress e biblioteca própria de 78 ícones. |
| **A8, rodadas 2 e 3** | 01/12/2026 | Bateria que acompanha o scroll, cards Vitals compactos, Journal em linhas modernas e modais arredondados. |
| **A10** | 01/12/2026 | Assistente de IA local com MLX (Qwen3 1.7B, Qwen3 4B, LFM2.5 2.6B) e `HealthContextBuilder`. |
| **A10+** | 02/12/2026 | Agente híbrido: API compatível com OpenAI na nuvem, API Key no Keychain e fallback offline para o Qwen 1.7B. |
| **A8, rodada 4** | 02/12/2026 | Paleta mais viva, arco da bateria preenchido e detalhe de treino com o mapa em destaque. |
| **A8, rodada 5** | 02/12/2026 | Liquid Glass nativo do iOS 26 e 3 temas: Claro, Escuro e Mega Escuro. |
| **Bateria Corporal v2** | 03/12/2026 | Fases 1 a 3: VFC em ln(SDNN) e RMSSD, baselines de 7 e 60 dias, blocos de 5 minutos e TRIMP de Banister. Teste de repouso acordado no PR #1 (06/12). |
| **Motores v3** | 06/12/2026 | Filtro de Lipponen-Tarvainen, arranque bayesiano com a coorte Lifelines, Bateria *Stock-and-Flow* em blocos de 5 minutos, FC ajustada por passos e EPOC, *Recovery Index*, Radar 2x2 e Índice de Hooper no Journal. |
| **Mobile v4** | 08 e 09/12/2026 | Home editorial, Activity Status, Monitor de Saúde 2x3, aba Biology com Idade Biológica (`BiologicalAgeEngine` e calibração PhenoAge opcional), Chat IA, correção dos cochilos e redesign premium da Biology. |
| **Stress, redesign** | 10 e 11/12/2026 | Palco em pixel art com personagem e cenário para cada zona (Great, Normal, Pay Attention e Overload), brilho ambiente e carinhas na matriz de blocos de 2 horas. |
| **Activity, redesign** | 10 e 11/12/2026 | Palco do Coach em pixel art numa academia, balão com o resumo dos últimos 7 dias feito pela IA (que abre o chat ao tocar), filtro de período animado e lista de treinos sem cortes de texto. |
| **Tema 8-Bit** | 12/12/2026 | Primeira Signature Skin, em 2 partes: paleta Dark RPG, fonte Silkscreen, cards com sombra dura, blocos de HP, gráficos em degrau, sons chiptune opcionais e versão para o Watch de 42 mm. |
| **Temas Pit Wall F1, Solarpunk e Art Déco 1920** | 12 e 13/12/2026 | `ThemeAssetResolver` para escolher as imagens de cada tema, personagens próprios nas abas Stress e Activity, visual do Watch de 42 mm e galeria de temas em Perfil > Aparência. |
| **Tema Califórnia Surf 70** | 13/12/2026 | Oitavo tema, com paleta de pôr do sol de 1970 e versão para o Watch de 42 mm. Também em 13/12: desfoque dos cenários de fundo ajustado em todos os temas e arco da Idade Biológica com o mesmo tamanho nos 8 temas. |
| **Revisão Master** | 21/12/2026 | Auditoria dos 7 motores, HealthKit, cache, concorrência, Design System e Watch: saldo da Bateria que fecha parcela por parcela, zonas de Stress únicas em todas as telas, treinos repetidos contados uma vez, diário protegido contra arquivo corrompido e 25 testes novos. |

### Fase B: Apple Watch

| Fase | Data | Entrega |
|------|------|---------|
| **B0** | 07/12/2026 | Probe isolado iPhone + Watch para provar o build sem Mac: simulador do Watch Series 11 de 42 mm, binário do Watch só arm64 (o ldid dá erro na fatia arm64_32) e, na rodada 2, validação do HealthKit no probe do Watch. |
| **B1** | 07/12/2026 | Target nativo `VitalPulseWatch` (watchOS 11) reaproveitando `Shared/`, sincronização por WatchConnectivity (`WatchSyncSnapshot`), tema OLED, cache do último resumo recebido e CI com testes de iPhone + Watch. O probe da B0 foi removido. |
| **B2** | 07/12/2026 | Check-in de Hooper (1 a 7) e tags rápidas direto do pulso, gravados no Journal do iPhone sem apagar o que já estava lá e com fila quando o iPhone está longe; estados de espera, desconexão e "Calibrando X/14d", Dynamic Type e capturas em 42, 46 e 49 mm. |
| **UI Watch, rodada 1** | 08/12/2026 | Visual no estilo Apple Vitals e Bevel otimizado para a caixa de 42 mm, com grade 2x2 na tela Vitals. |
| **UI Watch v2** | 08/12/2026 | Tela única que rola, botões de Sincronizar e Check-in no topo, histórico de 14 dias ao tocar em cada métrica e novo gráfico de estresse. |

### Infraestrutura e documentação

| Entrega | Data | O que mudou |
|---------|------|-------------|
| **README e ROADMAP** | 02/12/2026 | Primeira versão do README e deste arquivo. |
| **CI, testes do Watch** | 09/12/2026 | PR #4: o CI tenta abrir os testes do Watch mais uma vez quando o simulador falha ao abrir o app. |
| **README do Mobile v4** | 09/12/2026 | PR #2: README cobrindo Motores v3, Mobile v4 e Apple Watch. |
| **README e ROADMAP dos temas** | 13/12/2026 | Atualização para as abas Stress e Activity novas, os 8 temas e todas as fases acima. |

## Próximos passos (propostas, a confirmar)

> Os itens abaixo são sugestões. Nenhum deles foi decidido ainda.

### Fase A11: assistente mais confiável e mais transparente

- Pedir confirmação antes do primeiro envio de dados para a nuvem, mostrando o que será enviado.
- Opção para não incluir as notas do Journal no contexto enviado à nuvem.
- Respostas em streaming também no modo Nuvem (o modo Local já mostra o texto enquanto gera).
- Guardar o histórico das conversas localmente, com opção de apagar.
- Um conjunto fixo de perguntas de teste para comparar os modelos locais e detectar respostas inventadas, incluindo o resumo semanal do Coach.

### Fase A12: projeto open source de verdade

- Escolher e adicionar uma licença (`LICENSE`), já que o repositório é público mas ainda não tem uma.
- Conferir e registrar a licença e a origem das imagens dos temas e da fonte Silkscreen.
- `CONTRIBUTING.md` com o fluxo de fases, a regra de zero dados pessoais e como rodar os testes.
- Screenshots com dados de exemplo no README, gerados pelo próprio CI (um por tema, por exemplo).
- Versões e notas de release no GitHub a cada fase, com o `.ipa` anexado.

### Fase A13: uso no dia a dia

- Widgets na tela inicial e na tela bloqueada (Bateria Corporal e Readiness), seguindo o tema escolhido.
- Notificação matinal opcional com o resumo de prontidão.
- Atalhos da Siri / App Intents para perguntar ao assistente.

### Fase B3: Apple Watch, próximos passos

- Complicações no mostrador com a Bateria Corporal e o estresse do momento.
- Mostrar no Watch o resumo semanal do Coach.
