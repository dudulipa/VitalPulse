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

## Próximos passos (propostas, a confirmar)

> Os itens abaixo são sugestões. Nenhum deles foi decidido ainda.

### Fase A11: assistente mais confiável e mais transparente

- Pedir confirmação explícita antes do primeiro envio de dados para a nuvem, mostrando o que será enviado.
- Opção para não incluir as notas do Journal no contexto enviado à nuvem.
- Respostas em streaming também no modo Nuvem (o modo Local já mostra o texto enquanto gera).
- Guardar o histórico das conversas localmente, com opção de apagar.
- Um conjunto fixo de perguntas de teste para comparar os modelos locais e detectar respostas inventadas.

### Fase A12: projeto open source de verdade

- Escolher e adicionar uma licença (`LICENSE`), já que o repositório é público mas ainda não tem uma.
- `CONTRIBUTING.md` com o fluxo de fases, regra de zero dados pessoais e como rodar os testes.
- Screenshots com dados de exemplo no README, gerados pelo próprio CI.
- Versões e notas de release no GitHub a cada fase, com o `.ipa` anexado.

### Fase A13: uso no dia a dia

- Widgets na tela inicial e na tela bloqueada (Bateria Corporal e Readiness).
- Notificação matinal opcional com o resumo de prontidão.
- Atalhos da Siri / App Intents para perguntar ao assistente.

### Fase B: Apple Watch

- App de watchOS reaproveitando a camada `Shared/`, que já foi isolada de UIKit, SwiftUI, Charts e MapKit pensando nisso.
- Complicações com a Bateria Corporal e o estresse do momento.
