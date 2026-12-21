# Fórmulas e Motores Biométricos do VitalPulse (Arquitetura v3 — 5 Camadas)

> **Aviso de Transparência e Bem-estar:** O VitalPulse **não é um dispositivo médico e não substitui orientação profissional**. Todas as pontuações, índices e faixas calculados pelo VitalPulse são **aproximações próprias e transparentes** baseadas em literatura pública de fisiologia do exercício, cronobiologia e variabilidade da frequência cardíaca. Eles **não replicam algoritmos proprietários** de terceiros — portanto, não espere que os números coincidam com Whoop, Garmin, Oura ou Apple. O aplicativo exibe, em cada cartão, o detalhamento exato das entradas usadas (**"Entradas usadas"**), o nível de confiança do sinal e os principais fatores do dia.

Todas as durações seguem o padrão **`Xh YYm`** e a variabilidade cardíaca é sempre rotulada explicitamente como **`VFC (SDNN)`** ou **`VFC (RMSSD)`** com **separação inviolável** entre as duas métricas em todo o pipeline. O acesso ao HealthKit é estritamente **somente leitura** (nenhuma pontuação estimada é gravada no Apple Saúde e não há `enableBackgroundDelivery`).

---

## Visão Geral das 5 Camadas

1. **Camada 1 — Ingestão & Desduplicação (`HealthKitDataSource` / `MockDataSource`):** leitura somente leitura do HealthKit priorizando Apple Watch no sono (mesclando intervalos sobrepostos e descartando `inBed`), blocos de 5 minutos (`HKStatisticsCollectionQuery`), amostras `HKHeartbeatSeriesSample` e perfil biométrico (sexo biológico, idade, `FC máx`). Leituras impossíveis são descartadas na entrada (`VitalPlausibility`): FC fora de `25–240 bpm`, VFC `<= 0` ou `> 300 ms`, SpO2 fora de `50–100%`, respiração fora de `4–60 rpm`, temperatura fora de `30–43 °C` e treinos com duração `<= 0` ou energia negativa. O mesmo treino gravado por dois apps conta uma vez.
   - **`FC máx`:** Tanaka et al. (2001), $208 - 0{,}7 \cdot \text{idade}$, elevada pelo maior pico plausível observado no Saúde; o valor escolhido em Metas vence. Uma fórmula só em treinos, zonas, Stress, Bateria e Biology.
2. **Camada 2 — Qualidade de Sinal & Filtro Lipponen-Tarvainen (`RMSSDEngine`):** classificação e correção de batimentos ectópicos, omitidos e extras em séries R-R, com suspensão automática em anomalias elevadas (`artifactRatio > 25%`).
3. **Camada 3 — Baselines 7d/60d + Arranque Bayesiano Lifelines (`BaselineEngine`):** contração empírica de Bayes (`k = 4`) nos primeiros 29 dias usando normas demográficas da coorte Lifelines (Tegegne et al., 2020), transição suave para janela móvel pura de 60 dias (`n >= 30`), SWC individual, CV semanal (`> 8%`) e detecção de saturação parassimpática.
4. **Camada 4 — Núcleo Fisiológico:**
   - **Stress 5 min desacoplado por `aHR` + decaimento EPOC** (`StressEngine`)
   - **Bateria Corporal híbrida Stock-and-Flow 5 min `[5, 100]`** (`BodyBatteryEngine`)
   - **Sleep Score de 5 pilares com `Recovery Index` e Regularidade Circadiana** (`SleepScoreEngine`)
   - **Fadiga com Banister TRIMP bloco a bloco + modulador neuromuscular + EWMA 7d/28d** (`FatigueEngine`)
5. **Camada 5 — Saída Explicável & Radar Anti-Falso-Alarme (`PhysiologicalRadarEngine` + `HealthContextBuilder`):** confiança do sinal, top 3 contribuintes do dia, destaque de divergências, Radar multimétrico $\ge 2 \times 2$ (estritamente bem-estar) e Índice de Hooper (1–7) no Journal.

---

## 1. Camada 2: Filtro de Lipponen & Tarvainen (2019) e `VFC (RMSSD)` (`RMSSDEngine`)

### Entradas e Segmentação
- Série cronológica de `(timeSinceStart: TimeInterval, precededByGap: Bool)` vinda de `HKHeartbeatSeriesSample`.
- Quebra estrita de segmentos sempre que `precededByGap == true` ou quando o intervalo bruto $\text{RR}_j = (t_j - t_{j-1}) \times 1000\text{ ms}$ estiver fora dos limites fisiológicos grosseiros **`[300, 2000] ms`** (descartados como artefatos grosseiros sem cruzar lacunas).

### Classificação Adaptativa por Segmento Contínuo
Para cada intervalo $\text{RR}(j)$ de um segmento contínuo:
- Diferença sucessiva: $d\text{RR}_s(j) = \text{RR}(j) - \text{RR}(j-1)$
- Mediana local em janela móvel de **11 batimentos**: $\text{medRR}(j) = \text{median}(\text{RR}[j-5 \dots j+5])$
- Desvio assimétrico da mediana:
  $$m\text{RR}_s(j) = \begin{cases} 2 \cdot (\text{RR}(j) - \text{medRR}(j)) & \text{se } \text{RR}(j) < \text{medRR}(j) \\ \text{RR}(j) - \text{medRR}(j) & \text{caso contrário} \end{cases}$$
- Limiares adaptativos via desvio quartílico local $\text{QD} = (Q_3 - Q_1)/2$ em janela móvel de **91 batimentos** com fator $\alpha = 5{,}2$ (com piso mínimo seguro para séries sintéticas muito estáveis e teto fisiológico relativo para evitar mascaramento em contaminação $> 25\%$):
  $$\text{Th}_1(j) = 5{,}2 \cdot \text{QD}(|d\text{RR}_s|), \qquad \text{Th}_2(j) = 5{,}2 \cdot \text{QD}(|m\text{RR}_s|)$$
- Normalização: $d\text{RR}(j) = d\text{RR}_s(j) / \text{Th}_1(j)$ e $m\text{RR}(j) = m\text{RR}_s(j) / \text{Th}_2(j)$.

### Subespaços $S_1$ e $S_2$ ($c_1 = 0{,}13,\; c_2 = 0{,}17$) e Correção
1. **Subespaço $S_1$ (Ectópicos):** detecta pares curto-longo ou longo-curto via $S_{11}(j) = d\text{RR}(j)$ e $S_{12}(j) = \max(d\text{RR}_{j-1}, d\text{RR}_{j+1})$ (se $S_{11}>0$) ou $\min$ (se $S_{11}<0$). Corrigidos por **interpolação linear** entre vizinhos normais adjacentes.
2. **Subespaço $S_2$ (Longos/Curtos):**
   - **Batimento omitido (missed):** quando $|\text{RR}(j)/2 - \text{medRR}(j)| < \text{Th}_2(j)$ → **divide** $\text{RR}(j)$ em duas metades iguais $[\text{RR}(j)/2,\; \text{RR}(j)/2]$.
   - **Batimento extra:** quando $|\text{RR}(j) + \text{RR}(j+1) - \text{medRR}(j)| < \text{Th}_2(j)$ → **funde** $\text{RR}(j) + \text{RR}(j+1)$ em um único intervalo.
   - Outros desvios longos/curtos: corrigidos por interpolação linear.

### Cálculo Final e Regra de Qualidade / Anomalia
$$\text{RMSSD} = \sqrt{\frac{1}{M}\sum_{k=1}^{M} (\text{RR}^{\text{corr}}_{k} - \text{RR}^{\text{corr}}_{k-1})^2}\quad [\text{ms}], \qquad \ln(\text{RMSSD})$$

- **Regra de qualidade:** se `artifactRatio > 0.25` (fração elevada de batimentos anômalos) ou `< 20` diferenças sucessivas válidas, retorna `rmssdMs = nil` e `isHighAnomalyFlagged = (artifactRatio > 0.25)`, suspendendo o uso da época com mensagem neutra não diagnóstica.
- **Isolamento absoluto:** séries de `ln(RMSSD)` e `ln(SDNN)` jamais compartilham médias, desvios-padrão ou priors.

---

## 2. Camada 3: Baselines 7d/60d, Arranque Bayesiano (Lifelines) e Saturação Parassimpática (`BaselineEngine`)

### Tabela de Priors Demográficos — Coorte Lifelines (Tegegne et al., 2020)
Lookup interpolado linearmente por idade e sexo biológico para $\text{RMSSD}_{\text{prior}}$ (`ms`):

| Faixa Etária | Ponto Médio | Feminino (`ms`) | Masculino (`ms`) |
| :---: | :---: | :---: | :---: |
| 20–24 | 22 | `52,1` | `47,6` |
| 30–34 | 32 | `42,3` | `36,9` |
| 40–44 | 42 | `33,9` | `29,0` |
| 50–54 | 52 | `26,6` | `23,7` |
| 60–64 | 62 | `20,5` | `19,1` |
| 70–74 | 72 | `18,3` | `16,0` |

- Fallback sem idade/sexo: **`36,0 ms`** para RMSSD (e prior conservador equivalente para SDNN, `1,15 × RMSSD_prior` ou fallback `42,0 ms`, estritamente separado).

### Contração Empírica de Bayes (Cold-Start, $k = 4$ pseudonoites)
Para $n < 30$ noites válidas na métrica ativa (`ln(RMSSD)` ou `ln(SDNN)`):

$$w_n = \frac{n}{n + 4}, \qquad \mu_{\text{post}} = w_n \cdot \bar{x}_n + (1 - w_n) \cdot \ln(\text{prior})$$

$$\sigma_{\text{post}} = \max\left(0{,}05,\;\; \sqrt{w_n \cdot s_n^2 + (1 - w_n) \cdot 0{,}22^2}\right)$$

- Para $n \ge 30$ noites válidas: transição automática para a **janela móvel pura de 60 dias** ($\mu_{60d},\; \sigma_{60d}$).
- **Média aguda de 7 dias (`hrv7Valid`):** exige mínimo de **`4` leituras válidas** nos últimos 7 dias.
- **SWC individual (Smallest Worthwhile Change):** faixa normal $\mu_{\text{post}} \pm 0{,}5\,\sigma_{\text{post}}$ em espaço log, exponenciando $e^x$ apenas para exibição em `ms`.
- **Coeficiente de Variação semanal (`hrvWeeklyCVPercent`):** $\text{CV}_{7d} = 100 \cdot \sigma_{7d} / \mu_{7d}$ (em espaço log); valores **`> 8,0%`** sinalizam instabilidade autonômica discreta.
- **Demais baselines móveis de 60 dias:** `rhrNoite` (média dos 30 min de menor FC no sono), `respiratoryRate`, `wristTemperature` e `sleepDuration`.

### Detecção de Saturação Parassimpática
Em indivíduos com FCR basal muito baixa (**`<= 52 bpm`**), se na noite atual ocorrer simultaneamente **`zHRV < -0,5`** e **`zRHR > +0,5`** (ou seja, a VFC caiu *junto* com a FCR noturna caindo ainda mais abaixo da média pessoal — bradicardia vagal), o motor marca `probableParasympatheticSaturation = true` e **anula a penalização negativa de `zHRV`** (`effectiveZHRV = max(0, zHRV)`) no cálculo de $M_{\text{ANS}}$.

---

## 3. Camada 4A: Motor de Stress 5 min Desacoplado por `aHR` + EPOC (`StressEngine`)

Opera nativamente sobre os blocos de **5 minutos** (`FiveMinuteActivityBlock` com `avgHeartRateBpm`, `steps`, `isSleep`, `isWorkout`) e agrega de forma compatível para os 48 blocos de 30 min exibidos na aba `Stress`:

1. **FC Metabólica Esperada pelos Passos:**
   $$\text{HR}_{\text{met}} = \text{RHR}_{\text{base}} + \min(45{,}0,\; \text{steps}_{\text{ef}} \times 0{,}065)$$
   Os passos dos 10 min anteriores também contam, porque a FC demora a cair depois de andar ou subir escada:
   $$\text{steps}_{\text{ef}}[i] = \max\big(\text{steps}[i],\; 0{,}5 \cdot \text{steps}[i-1],\; 0{,}25 \cdot \text{steps}[i-2]\big)$$
   (só blocos vizinhos de verdade e que não são de treino).
2. **Buffer de Decaimento EPOC Pós-Treino (2 horas):**
   Nos $t \in [0, 120]\text{ min}$ após o encerramento de um treino, aplica-se um buffer exponencial decrescente a partir de $\sim 18\text{ bpm}$ (modulado pela intensidade do treino):
   $$\text{epocBuffer}(t) = 18{,}0 \cdot f_{\text{int}} \cdot e^{-t / 40{,}0}$$
   (≈ 6 bpm aos 45 min, ≈ 1 bpm aos 2 h). Com a janela antiga de 30 min ($\tau = 15$), o pós-treino marcava ~60 ("Atenção") por cerca de uma hora.
   Isso evita que a recuperação cardiovascular pós-corrida ou musculação seja classificada falsamente como estresse mental.
3. **Frequência Cardíaca Adicional (`aHR` — resíduo simpático não metabólico):**
   $$\text{aHR} = \max\big(0,\;\; \text{FC}_{\text{média}} - (\text{HR}_{\text{met}} + \text{epocBuffer})\big)$$
4. **Índice de Stress $S(t) \in [0, 100]$:**
   - Normalizado frente à reserva cardíaca individual ($\text{FC}_{\max} - \text{RHR}_{\text{base}}$):
     $$S_{\text{base}} = \text{clamp}\left(8{,}0 + 92{,}0 \cdot \frac{\text{aHR}}{\max(40{,}0,\; 0{,}32 \cdot (\text{FC}_{\max} - \text{RHR}_{\text{base}}))},\;\; 5,\;\; 100\right)$$
   - Modulado pela leitura de `VFC (SDNN)` mais próxima dentro de **$\pm 90\text{ min}$**: VFC acima do baseline reduz $S(t)$ em até `-10`, abaixo eleva em até `+10`, e o efeito cai em linha reta até zero aos 90 min da leitura:
     $$\Delta_{\text{VFC}} = \text{clamp}\big(-25 \cdot \tfrac{\text{SDNN} - \overline{\text{SDNN}}}{\max(15,\, \overline{\text{SDNN}})},\; -10,\; 10\big) \cdot \big(1 - \tfrac{|\Delta t|}{90\text{ min}}\big)$$
   - **Faixas (uma escala só em todo o app e no Watch):** `0–25` Great / baixo, `26–50` Normal, `51–75` Atenção, `76–100` Sobrecarga. Carinhas, matriz e pílulas do Watch usam as mesmas fronteiras (`0–25`, `26–50`, `51–100`).
   - Blocos `.workout` permanecem separados como esforço físico intencional. Uma meia hora só vira treino quando ele ocupa pelo menos metade dela (ou quando não sobra leitura fora do treino).
   - **Lacunas sem FC:** interpola apenas lacunas curtas de até **`15 min` (`<= 3` blocos de 5 min)**; lacunas maiores permanecem `.noData` (**`"Sem dados"`**) sem criar pontes artificiais.
   - Também calcula o stress nos blocos de sono (`isSleep == true`) para acionar o freio de dominância simpática na Bateria Corporal.

---

## 4. Camada 4B: Bateria Corporal Híbrida Stock-and-Flow 5 min (`BodyBatteryEngine`)

Integrador sequencial em blocos de **5 minutos** ($\Delta t = \frac{1}{12}\text{ h}$) na escala estrita **`[5, 100]`** com fonte única de verdade (`left == timeline.last?.level`).

### De Onde Parte e Como Fecha a Conta
- **Saldo ao dormir:** a bateria com que o dia anterior terminou. Se ontem não está salvo, ontem e anteontem são recalculados pelo motor completo (`BatteryCarryOverResolver`). Dia sem sono nem FC não vira saldo.
- **Primeiro dia, sem saldo conhecido:** parte de `50` e a recarga do sono principal vai no máximo até $55 + 0{,}30 \cdot \text{Sleep Score}$ (`55–85`), nunca `99%`.
- **Fechamento exato:** `ao dormir + ganho − gasto = agora`. As parcelas inteiras (`Sono`, `Cochilos`, `Repouso`; `Treino`, `Movimento`, `Stress`, `Basal`) são repartidas pelo maior resto e somam exatamente o ganho e o gasto.
- **Sono que já é da noite seguinte** (deitar às 23:00) não recarrega o dia que termina: a recarga conta uma vez, no dia seguinte.

### Constantes Calibradas
| Constante | Valor | Papel Fisiológico |
| :--- | :---: | :--- |
| `k_basal` | `1,6 pts/h` | Custo metabólico/vigília basal |
| `k_stress` | `7,5 pts/h` | Penalização convexa de stress elevado |
| `k_ex` | `0,28 pts/TRIMP` | Drenagem de exercício, escalada por `fitnessScale` |
| `k_sleep` | `12,5 pts/h` | Taxa base de recarga no sono |
| `k_rest` | `3,5 pts/h` | Micro-recarga opcional em repouso profundo acordado |

- **Escala de Condicionamento Aeróbio (`CTL 28d`):**
  $$\text{fitnessScale} = \text{clip}\big(1{,}0 - (\text{CTL}_{28d} - 40{,}0)\cdot 0{,}004,\;\; 0{,}78,\;\; 1{,}18\big)$$

### Multiplicador Autonômico ($M_{\text{ANS}}$), Saturação e Circadiano
- **Convenção explícita de sinal:** $z_{\text{HRV}} > 0$ = VFC acima da média; $z_{\text{RHR}} = (\mu_{\text{RHR},60d} - \text{rhrNoite}) / \max(\sigma_{\text{RHR},60d},\; 1{,}5) > 0$ = FC noturna **abaixo** da média (melhor recuperação, aumenta $M_{\text{ANS}}$; FC mais alta gera $z_{\text{RHR}} < 0$ e reduz $M_{\text{ANS}}$):
  $$M_{\text{ANS}} = \text{clip}\big(1{,}0 + 0{,}22 \cdot z_{\text{HRV,eff}} + 0{,}18 \cdot z_{\text{RHR}},\;\; 0{,}25,\;\; 1{,}35\big)$$
  onde $z_{\text{HRV,eff}} = \max(0, z_{\text{HRV}})$ quando `probableParasympatheticSaturation == true`.
- **Saturação suave** com $\tilde{B} = (B - 5) / 95 \in [0, 1]$:
  $$\text{sat}_{\text{charge}} = \text{clip}\!\left(1{,}15 \cdot \left(\max(0,\; 1 - \tilde{B}^{2{,}2})\right)^{0{,}55},\;\; 0,\;\; 1\right)$$
  $$\text{sat}_{\text{drain}} = \begin{cases} (\tilde{B}/0{,}15)^{0{,}5} & \text{se } \tilde{B} < 0{,}15 \\ 1{,}0 & \text{caso contrário} \end{cases}$$
- **Modulação circadiana** ancorada ao horário habitual de acordar (fallback `07:00` local):
  $$C(t) = 1{,}0 + 0{,}15 \cdot \sin\!\left(\frac{2\pi (\text{hoursSinceWake} - 2{,}0)}{24{,}0}\right)$$

### As 6 Leis de Fluxo por Bloco de 5 min ($\Delta t = 1/12\text{ h}$)
1. **Sono / Sesta com Baixo Stress (`isSleep == true` e $S < 35$):**
   - $m_{\text{stage}} = 1{,}25$ (primeira metade / `asleepDeep`), $0{,}95$ (segunda metade / `asleepREM` ou `asleepCore`), $m_{\text{nap}} = 0{,}65$ para sestas diurnas (`15 min` a `3 h`).
   - $\Delta B = +k_{\text{sleep}} \cdot m_{\text{stage}} \cdot M_{\text{ANS}} \cdot \text{sat}_{\text{charge}} \cdot (1 - S/70) \cdot \Delta t$
2. **Sono sob Dominância Simpática (`isSleep == true` e $S \ge 35$, ex.: álcool, estresse agudo noturno):**
   - Paralisa recarga e aplica desgaste suave: $\Delta B = -2{,}0 \cdot ((S - 35)/65) \cdot \text{sat}_{\text{drain}} \cdot \Delta t$.
3. **Exercício Físico (`isWorkout == true`) e Movimento (`steps > 300` fora de treino, em parcela própria):**
   - TRIMP de Banister do bloco de 5 min + componente neuromuscular se modalidade de força/HIIT/Core (fallback seguro via passos sem FC). O Stress não gasta bateria nesses blocos: o mesmo intervalo nunca é cobrado duas vezes.
   - $\Delta B = -(k_{\text{basal}}\Delta t + k_{\text{ex}}\cdot \text{fitnessScale}\cdot \text{TRIMP}_{5m}) \cdot \text{sat}_{\text{drain}}$.
4. **Vigília em Repouso Profundo Sustentado ($S \le 25$ e `steps < 20` por $\ge 4$ blocos seguidos = `20 min`):**
   - `allowAwakeMicroRecharge == true`: $\Delta B = +k_{\text{rest}} \cdot ((25 - S)/25) \cdot M_{\text{ANS}} \cdot \text{sat}_{\text{charge}} \cdot \Delta t$.
   - `allowAwakeMicroRecharge == false` (padrão): $\Delta B = -(0{,}35 \cdot k_{\text{basal}}) \cdot \text{sat}_{\text{drain}} \cdot \Delta t$ (desacelera a queda sem jamais subir acordado).
5. **Vigília Normal / Stress ($S > 25$ ou repouso não sustentado):**
   - $s_n = \max(0, (S - 25)/75)$
   - $\Delta B = -(k_{\text{basal}}\cdot C(t) + k_{\text{stress}}\cdot s_n^{1{,}35}) \cdot \text{sat}_{\text{drain}} \cdot \Delta t$.
6. **Relógio Fora do Pulso (`.noData`):**
   - Lacunas diurnas `< 2h`: taxa basal + fator de passos do iPhone, reduzindo a confiança do sinal.
   - Lacunas noturnas `> 25%` sem FC/sono: atenua recarga e sinaliza `confidenceLevel = .low`.

### Saída Explicável
- `sleepGain` ($\Delta B_{\text{sleep}}$), `napGain`, `restGain`, `workoutDrain`, `movementDrain`, `stressDrain`, `basalDrain`.
- `confidenceLevel`: `.high`, `.medium`, `.low` ou `.calibrating(days, target)`.
- `topContributors`: os 3 maiores fatores do dia (ex.: `Sono +62`, `Treino -24`, `Stress -16`).
- `divergenceHighlight`: alerta neutro de divergência (ex.: sono longo com VFC abaixo da faixa, stress noturno alto, saturação parassimpática ou artefatos R-R elevados).

---

## 5. Sleep Score — 5 Pilares Calibrados (`SleepScoreEngine`, `0–100`)

1. **Duração vs. Meta (`35%`):** razão `totalAsleepMinutes / sleepTargetMinutes` (`100` entre `100%–115%` da meta).
2. **Eficiência Real do Apple Watch (`15%`):** estritamente `asleep / (asleep + awake)` (JAMAIS usa `inBed`). Com estágios e nenhum minuto acordado vale `100%`; sem estágios e sem registro de despertares não há o que medir e o peso é redistribuído.
3. **Arquitetura de Estágios (`15%`):** alvo combinado `REM + Profundo` ajustado para **`30%–45%`** (compensando a subestimação conhecida do pulso em sono profundo).
4. **Índice de Recuperação — `Recovery Index` (`20%`):** calcula quantas horas de sono restaram **após o instante do mínimo suavizado da FC noturna** (`hoursAfterMinHR`). $\ge 6\text{h}$ = `100`; mínimo tardio (1–2h antes de acordar, típico de refeição pesada ou álcool) reduz proporcionalmente a nota até o piso `15`.
5. **Regularidade Circadiana (`15%`):** desvio absoluto do horário de dormir (`bedtimeStart`, com envolvimento circular na meia-noite) frente à mediana dos últimos 14 dias: $\le 30\text{ min}$ = `100`; `30–90 min` = `100 → 60`; $> 90\text{ min}$ = penalização acentuada. Redistribuído automaticamente se houver `< 4` noites válidas.

---

## 6. Fadiga / TRIMP Bloco a Bloco & EWMA 7d/28d (`FatigueEngine`)

- **Banister TRIMP integrado amostra a amostra / bloco a bloco:**
  $$\text{HR}_r = \text{clip}\!\left(\frac{\text{FC} - \text{RHR}}{\max(\text{FC}_{\max} - \text{RHR},\; 20)},\; 0,\; 1\right)$$
  $$\text{TRIMP}_{\Delta t} = \begin{cases} \Delta t \cdot \text{HR}_r \cdot 0{,}86 \cdot e^{1{,}67\,\text{HR}_r} & \text{feminino} \\ \Delta t \cdot \text{HR}_r \cdot 0{,}64 \cdot e^{1{,}92\,\text{HR}_r} & \text{masculino / não informado} \end{cases}$$
  A integração por segmento preserva a convexidade exponencial (evitando a subestimação de ~13–15% em treinos intervalados causada por usar apenas a FC média da sessão).
- **Rotina fora dos treinos:** $\min\big(25,\; \max(\text{kcal}_r / 15,\; 20 \cdot \text{kcal}_r / \text{kcal}_{\text{base}})\big)$, com $\text{kcal}_r$ = calorias ativas menos as dos treinos. Dia sem treino e com passos reais fica em esforço leve, e registrar um treino nunca baixa o Esforço.
- **Modulador Neuromuscular para Força / Anaeróbico:** em Musculação (`0,55 u.a./min`), Treino Funcional (`0,45`), HIIT (`0,40`) e Core (`0,35`), soma carga neuromuscular escalada opcionalmente por `sRPE` (`sRPE / 6`).
- **EWMA de Carga:** $\alpha_{\text{ATL}} = 2/(7+1) = 0{,}25$ e $\alpha_{\text{CTL}} = 2/(28+1) \approx 0{,}06897$. A razão **ATL/CTL** é exibida exclusivamente como **contexto de progressão de carga** (nunca como promessa de previsão de lesão).

---

## 7. Radar de Sobrecarga Fisiológica Anti-Falso-Alarme $\ge 2 \times 2$ (`PhysiologicalRadarEngine`)

Monitora 4 biomarcadores noturnos independentes contra seus baselines de 60 dias:
1. **FCR noturna** (desfavorável: $> \mu + 1{,}0\,\sigma$)
2. **VFC noturna** (desfavorável: $< \mu - 1{,}0\,\sigma$, respeitando isolamento RMSSD/SDNN e neutralizada em saturação parassimpática)
3. **Temperatura do Pulso** (desfavorável: $> \mu + 1{,}0\,\sigma$)
4. **Frequência Respiratória** (desfavorável: $> \mu + 1{,}0\,\sigma$)

- **Regra $\ge 2 \times 2$:** só aciona `.elevatedLoad(markers, consecutiveNights)` quando **pelo menos 2 biomarcadores independentes** estiverem simultaneamente fora da faixa normal (`> 1,0 SD` na direção desfavorável) por **pelo menos 2 noites consecutivas**.
- Copy estritamente de bem-estar, nunca diagnóstica.

---

## 8. Índice de Hooper (`JournalModels`), Zonas Cardíacas, Baseline por Esporte e Históricos

- **Índice de Hooper (`HooperCheckIn`, 1–7):** 4 itens opcionais (`Fadiga`, `Estresse`, `Dor muscular`, `Qualidade do sono`, soma `4–28`), armazenados de forma retrocompatível no `DailyJournalEntry` e enviados de forma anonimizada ao Assistente de IA.
- **Zonas Cardíacas (`Z1–Z5`):** faixas de `50–60%`, `60–70%`, `70–80%`, `80–90%`, `90–100%+` da `FC máx` com limite de `60 s` por intervalo entre amostras.
- **Ganho de Elevação:** altitude suavizada em ±10 s e histerese de 3 m, para o ruído do GPS não virar subida.
- **Baseline por Esporte (`90d`, mínimo 3 sessões) e Recuperação Cardíaca (1 min pós-treino):** mantidos intactos em `ActivityEngine`.
- **Históricos 7/30/90 dias (`HistoryEngine`):** dias sem leitura permanecem `nil` (`"Sem dados"`) sem preenchimento falso com zero.
