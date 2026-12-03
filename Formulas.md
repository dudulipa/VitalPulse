# Fórmulas e Motores Biométricos do VitalPulse

> **Aviso de Transparência e Bem-estar:** O VitalPulse **não é um dispositivo médico e não substitui orientação profissional**. Todas as pontuações, índices e faixas calculados pelo VitalPulse são **aproximações próprias e transparentes** baseadas em literatura pública de fisiologia do exercício e variabilidade da frequência cardíaca. Eles **não replicam algoritmos proprietários** de terceiros — portanto, não espere que os números coincidam com Whoop, Garmin, Oura ou Apple. O aplicativo exibe, em cada cartão, o detalhamento exato das entradas usadas no cálculo (**"Entradas usadas"**).

Todas as durações são exibidas no padrão `Xh YYm` e a variabilidade cardíaca é sempre rotulada explicitamente como **`VFC (SDNN)`** ou **`VFC (RMSSD)`** conforme a fonte utilizada no cálculo.

---

## 1. Baselines Móveis de 30 Dias e Período de Calibração

### Entradas
- Histórico leve dos **30 dias anteriores** à data selecionada (`DailyBaselineSample`), sem incluir o dia atual no cálculo do baseline para evitar auto-viés.
- Métricas monitoradas:
  1. **Sono Total** (`min`, exibido em `Xh YYm`)
  2. **`VFC (SDNN)`** (`ms`)
  3. **FC em Repouso** (`bpm`)
  4. **FC no Sono** (`bpm`)
  5. **Frequência Respiratória** (`resp/min`)
  6. **Temperatura do Pulso** (`°C`)
  7. **Carga Diária de Treino** (`u.a.`)

### Estatística e Faixa Normal
Para cada métrica com $N \ge 7$ dias válidos nos últimos 30 dias:

$$\mu = \frac{1}{N}\sum_{i=1}^{N} x_i, \qquad \sigma = \sqrt{\frac{1}{N}\sum_{i=1}^{N} (x_i - \mu)^2}$$

$$\text{Faixa Normal} = [\mu - \max(\sigma, \sigma_{\min}),\;\; \mu + \max(\sigma, \sigma_{\min})]$$

Onde $\sigma_{\min}$ impede que séries com baixa variância criem faixas estreitas demais:
- Sono: `30 min` | `VFC (SDNN)`: `6 ms` | FC em Repouso / FC no Sono: `3 bpm` | Freq. Respiratória: `0,8 resp/min` | Temp. do Pulso: `0,20 °C` | Carga Diária: `10 u.a.`

### Status de Calibração
- **`< 7` dias válidos (`Calibrando X/7d`):** o app exibe o aviso de calibração inicial e utiliza faixas populacionais conservadoras como fallback:
  - Sono: `7h 00m` – `9h 00m` (`420–540 min`)
  - `VFC (SDNN)`: `35 – 85 ms`
  - FC em Repouso: `48 – 68 bpm`
  - FC no Sono: `45 – 65 bpm`
  - Freq. Respiratória: `12,0 – 17,0 resp/min`
  - Temp. do Pulso: `36,00 – 36,90 °C`
  - Carga Diária: `20 – 65 u.a.`
- **`7` a `13` dias válidos (`Provisório X/14d`):** baseline pessoal já ativo, em ajuste fino.
- **`>= 14` dias válidos (`Calibrado`):** baseline pessoal consolidado.

### Casos de Borda
- Sem leitura no dia selecionado: status `Sem dados` (`insufficientData`).
- Dias sem relógio no histórico são ignorados no denominador $N$ de cada métrica individual.

---

## 2. Sleep Score (0–100)

### Entradas
- Janela noturna de `18:00` do dia anterior até `14:00` do dia selecionado, priorizando Apple Watch e mesclando intervalos sobrepostos.
- Meta de sono configurável (padrão: **`8h 00m` = `480 min`**).
- Estágios mesclados: `REM`, `Essencial (Core)`, `Profundo (Deep)`, `Não especificado`, `Acordado`.
- Recuperação noturna: `FC no Sono` (`bpm`) e `VFC (SDNN)` (`ms`) comparados aos baselines de 30 dias.

### Pilares e Pesos
1. **Duração Total — peso `45%`:**
   - $r = \text{totalAsleepMinutes} / \text{targetSleepMinutes}$
   - Se $r \le 1{,}0$: $S_{\text{dur}} = \text{clamp}(100 \cdot r,\; 0,\; 100)$
   - Se $1{,}0 < r \le 1{,}15$: $S_{\text{dur}} = 100$
   - Se $r > 1{,}15$: $S_{\text{dur}} = \text{clamp}(100 - (r - 1{,}15)\cdot 80,\; 70,\; 100)$
2. **Arquitetura de Estágios (`REM + Profundo`) — peso `25%`:**
   - $p = (\text{REM} + \text{Profundo}) / \text{totalAsleepMinutes}$
   - Faixa alvo `35% – 45%`: $S_{\text{arq}} = 100$
   - Se $p < 0{,}35$: $S_{\text{arq}} = \text{clamp}((p / 0{,}35)\cdot 100,\; 20,\; 100)$
   - Se $p > 0{,}45$: $S_{\text{arq}} = \text{clamp}(100 - ((p - 0{,}45)/0{,}30)\cdot 35,\; 65,\; 100)$
3. **Eficiência / Fragmentação — peso `15%`:**
   - $e = \text{totalAsleepMinutes} / (\text{totalAsleepMinutes} + \text{awakeMinutes})$
   - Se $e \ge 0{,}92$: $S_{\text{ef}} = 100$
   - Se $e < 0{,}92$: $S_{\text{ef}} = \text{clamp}(((e - 0{,}65)/0{,}27)\cdot 100,\; 0,\; 100)$
4. **Recuperação Fisiológica Noturna — peso `15%`:**
   - Subcomponente FC no Sono: $R_{\text{FC}} = \text{clamp}(75 + (\text{baselineFC} - \text{sleepFC})\cdot 5{,}0,\; 20,\; 100)$
   - Subcomponente `VFC (SDNN)`: $R_{\text{VFC}} = \text{clamp}(75 + (\text{VFC}/\text{baselineVFC} - 1{,}0)\cdot 60{,}0,\; 20,\; 100)$
   - $S_{\text{rec}}$ é a média dos subcomponentes disponíveis.

### Fórmula Final e Casos de Borda
$$\text{SleepScore} = \text{clamp}\left(\text{round}\left(\frac{\sum w_k \cdot S_k}{\sum w_k}\right),\; 0,\; 100\right)$$

- Se `totalAsleepMinutes == 0`: retorna `nil` (**`"Sem dados de sono"`**).
- Se faltarem estágios detalhados ou sinais fisiológicos noturnos, os pesos ausentes são **redistribuídos proporcionalmente** entre os pilares disponíveis (nunca penalizando por sensor ausente).

---

## 3. Fatigue / ATL (Acute Training Load)

### Entradas
- Lista de treinos do dia (duração, FC média, calorias ativas) e calorias ativas acumuladas do dia (`kcal`).
- Série cronológica de `dailyTrainingLoad` dos últimos 28–30 dias.

### Carga Diária (`DailyLoad`)
Para cada treino do dia:
- **Com FC média:** estima fração de reserva cardíaca $f = \text{clamp}((\text{FC}_{\text{média}} - \text{FCR}) / \max(40,\; 190 - \text{FCR}),\; 0{,}15,\; 1{,}0)$:
  $$\text{Load}_{\text{treino}} = \text{minutos} \cdot (0{,}4 + 1{,}6 \cdot f)$$
- **Sem FC média (fallback):** usa $\text{kcalAtivas} / 8{,}0$ se disponível, ou $\text{minutos} \cdot 0{,}75$.
- **Atividade fora de treinos:** se houve treinos, soma até `15 u.a.` de calorias ativas residuais ($\text{kcalResidual}/30$); se não houve treinos, soma $\min(25,\; (\text{kcalAtivas} / \text{baselineKcal}) \cdot 20)$ (fallback de baseline `450 kcal`).
- Clamping da carga diária em `[0, 150]`.

### Média Móvel Exponencial (ATL 7d e CTL 28d)
- $\alpha_{\text{ATL}} = \frac{2}{7 + 1} = 0{,}25$
- $\alpha_{\text{CTL}} = \frac{2}{28 + 1} \approx 0{,}06897$

Iterando cronologicamente dia a dia ($t = 1 \dots T$):

$$\text{ATL}_t = \alpha_{\text{ATL}} \cdot L_t + (1 - \alpha_{\text{ATL}}) \cdot \text{ATL}_{t-1}$$

$$\text{CTL}_t = \alpha_{\text{CTL}} \cdot L_t + (1 - \alpha_{\text{CTL}}) \cdot \text{CTL}_{t-1}$$

### Classificação
- `ATL < 25`: **Leve**
- `25 <= ATL < 55`: **Moderada**
- `55 <= ATL < 85` (e $\text{ACWR} = \text{ATL}/\text{CTL} \le 1{,}35$): **Alta**
- `ATL >= 85` ou ($\text{CTL} \ge 15$ e $\text{ACWR} > 1{,}35$): **Sobrecarga**

---

## 4. Curva de Stress 24h (0–100)

### Estrutura dos Blocos
- O dia é dividido em **48 blocos de 30 minutos** (`00:00` a `23:30`). Para o dia de **Hoje**, são avaliados apenas os blocos até o horário atual.

### Regras por Bloco
1. **Exclusão de Treinos (`.workout`):** qualquer bloco que sobreponha um treino registrado é marcado como `.workout` (`value = nil`) para que o esforço físico intencional não distorça o índice de stress fisiológico.
2. **FC Fora de Treino (`.measured`):**
   - Referência: $\text{FCR}_{\text{ref}} = \text{FCR do dia} \;\text{ou}\; \text{baseline FCR 30d} \;\text{ou}\; 60\text{ bpm}$.
   - Elevação: $\Delta\text{FC} = \text{FC}_{\text{média do bloco}} - \text{FCR}_{\text{ref}}$.
   - Stress base: $S_{\text{base}} = \text{clamp}((\Delta\text{FC} / 45{,}0) \cdot 100,\; 5,\; 100)$.
3. **Modulação por `VFC (SDNN)`:**
   - Se houver amostra de `VFC (SDNN)` dentro de $\pm 60\text{ min}$ do centro do bloco:
     $$\Delta_{\text{VFC}} = \text{clamp}\left(-\frac{\text{VFC} - \text{VFC}_{\text{baseline}}}{\max(15,\; \text{VFC}_{\text{baseline}})} \cdot 25,\;\; -20,\;\; +20\right)$$
   - `VFC (SDNN)` acima do baseline reduz o stress; abaixo do baseline eleva o stress.
   - Valor do bloco: $\text{clamp}(\text{round}(S_{\text{base}} + \Delta_{\text{VFC}}),\; 0,\; 100)$.
4. **Interpolação vs. `"Sem dados"`:**
   - **Lacuna de exatamente 1 bloco (`30 min`)** cercada por dois blocos `.measured`: interpolação linear entre os vizinhos, marcada como `.interpolated`.
   - **Lacuna de 2 ou mais blocos consecutivos (`>= 60 min`)** (ex.: relógio fora do pulso carregando) ou nas extremidades sem vizinhos: **não é inventada** — recebe `value = nil` e estado `.noData` (**`"Sem dados"`**).

---

## 5. Bateria Corporal v2 — Arquitetura Fisiológica de 3 Fases (`5–100`)

A Bateria Corporal opera na **escala estrita `5...100`** (piso `5`, teto `100`), em simulação sequencial de **blocos de 5 minutos** (`0...287`, até o bloco atual no dia de Hoje), 100% pura e determinística, somente leitura do HealthKit (jamais gravada de volta no Apple Saúde e sem `enableBackgroundDelivery`).

### Baselines Isolados de 7 e 60 Dias (`BaselineEngine`)
Para evitar distorções entre métricas fisiológicas diferentes, o motor mantém séries **estritamente separadas** nos últimos 60 dias e nos últimos 7 dias:
- **`ln(SDNN)` noturno (`sdnn60Mean`, `sdnn60StdDev`, `sdnn7Mean`, `sdnnValidDays`):** mediana de $\ln(\text{SDNN})$ apenas das amostras de `heartRateVariabilitySDNN` coletadas **dentro da janela de sono** da noite (se não houver leitura intra-sono, permanece `nil` — nunca fabricada).
- **`ln(RMSSD)` noturno (`rmssd60Mean`, `rmssd60StdDev`, `rmssd7Mean`, `rmssdValidDays`):** mediana de $\ln(\text{RMSSD})$ calculada na Fase 3 a partir de `HKHeartbeatSeriesSample` dentro da janela de sono. **Regra crítica de isolamento:** uma noite em RMSSD **nunca** é comparada contra média/desvio-padrão de SDNN (nem vice-versa).
- **`rhrNoite` (`rhr60Mean`, `rhr60StdDev`, `rhrValidDays`):** menor média de frequência cardíaca em janela de 30 minutos durante a janela de sono (fallback para `restingHeartRate` se não houver amostras intra-sono).

---

### Fase 1 — Recuperação Noturna (Fator $Q$ e Taxa de Carga)

1. **Escolha Segura da Fonte de VFC e Calibração (`14 noites`):**
   - Se a noite possui `nightLnRMSSD` **e** `rmssdValidDays >= 14`: usa o par isolado de RMSSD e rotula **`VFC (RMSSD)`**.
   - Caso contrário, se a noite possui `nightLnSDNN` **e** `sdnnValidDays >= 14`: usa o par isolado de SDNN e rotula **`VFC (SDNN)`**.
   - Nos primeiros `< 14` dias válidos ou se a noite não teve leitura de VFC: aplica $z_{\text{HRV}} = 0$ (sem inventar valor) e exibe o badge discreto **`Calibrando (X/14 noites)`**.

2. **Z-scores Estabilizados (`7d + 60d`) e Mapeamento Linear:**
   $$\text{hrvMix} = 0{,}5 \cdot \text{hrvNoite} + 0{,}5 \cdot \overline{\text{hrv}}_{7d}$$
   $$z_{\text{HRV}} = \text{clamp}\left(\frac{\text{hrvMix} - \mu_{\text{HRV},60d}}{\max(\sigma_{\text{HRV},60d},\; 0{,}01)},\;\; -2{,}0,\;\; +2{,}0\right)$$
   $$z_{\text{RHR}} = \text{clamp}\left(\frac{\mu_{\text{RHR},60d} - \text{rhrNoite}}{\max(\sigma_{\text{RHR},60d},\; 0{,}5)},\;\; -2{,}0,\;\; +2{,}0\right)$$
   $$f(z) = \frac{z + 2{,}0}{4{,}0} \in [0,\; 1]$$
   *(FC noturna menor que a média de 60 dias gera $z_{\text{RHR}} > 0$.)*

3. **Componente de Sono ($S$) com Correção de Eficiência do Apple Watch:**
   - **Horas dormidas (`hoursSlept`):** soma dos intervalos mesclados de `asleepCore + asleepDeep + asleepREM + asleepUnspecified`, priorizando o Apple Watch.
   - **Eficiência real (`sleepEfficiency`):** calculada estritamente sobre estágios de sono do Apple Watch — **não usa `inBed`** (que o iPhone infla com tempo mexendo no celular):
     $$e = \begin{cases} \frac{\text{asleepMinutes}}{\text{asleepMinutes} + \text{awakeMinutes}} & \text{se } \text{awakeMinutes} > 0 \\ 0{,}85 & \text{fallback quando } \text{asleepMinutes} > 0 \text{ e } \text{awakeMinutes} = 0 \end{cases}$$
   - Com $\text{sleepTargetHours} = \max(\text{targetSleepMinutes}/60,\; 6{,}0)$ (padrão `8,0 h`):
     $$S = 0{,}7 \cdot \min\left(\frac{\text{hoursSlept}}{\text{sleepTargetHours}},\; 1{,}0\right) + 0{,}3 \cdot \text{clamp}(e,\; 0,\; 1)$$

4. **Fator de Recuperação ($Q$), Taxa Horária e Encadeamento Noturno:**
   $$Q = 0{,}45 \cdot f(z_{\text{HRV}}) + 0{,}25 \cdot f(z_{\text{RHR}}) + 0{,}30 \cdot S$$
   $$\text{chargeRatePerHour} = 4{,}0 + 10{,}0 \cdot Q \quad (\text{de } 4\text{ pts/h ruim até } 14\text{ pts/h ótima})$$
   $$\text{totalNightCharge} = \text{hoursSlept} \times \text{chargeRatePerHour}$$
   - **Ponto inicial (`bateriaAoDormir`):** último saldo `left` salvo do dia anterior no `DailySummaryCache` (`50` no primeiro uso).
   - A carga noturna é distribuída proporcionalmente nos blocos de 5 minutos com `isSleep == true` (aplicando eventual porção de sono pré-meia-noite ao `startLevel` até o teto `100`, sem criar saltos artificiais durante o dia).

---

### Fase 2 — Descarga e Repouso Diurno (Blocos de 5 Minutos + TRIMP de Banister)

Com $\text{rhrBase} = \mu_{\text{RHR},60d} \;\text{ou}\; \text{rhrNoite} \;\text{ou}\; \text{FCR} \;\text{ou}\; 60\text{ bpm}$ e $\text{FC}_{\text{máx}}$ resolvida na prioridade: **maior FC em treinos nos últimos 30 dias $\to$ `UserGoals.maxHeartRateBpm` editada $\to$ $220 - \text{idade}$ $\to$ fallback `190 bpm`**:

- **TRIMP de Banister por bloco de `5 min`:**
  $$\text{HR}_r = \text{clamp}\left(\frac{\text{FC} - \text{rhrBase}}{\max(\text{FC}_{\text{máx}} - \text{rhrBase},\; 20{,}0)},\;\; 0,\;\; 1\right)$$
  $$\text{TRIMP}_{5\text{m}} = \begin{cases} 5{,}0 \cdot \text{HR}_r \cdot 0{,}86 \cdot e^{1{,}67 \cdot \text{HR}_r} & \text{sexo feminino} \\ 5{,}0 \cdot \text{HR}_r \cdot 0{,}64 \cdot e^{1{,}92 \cdot \text{HR}_r} & \text{sexo masculino ou não informado} \end{cases}$$

Para cada bloco de 5 minutos **acordado** (`isSleep == false`) em ordem cronológica (mantendo o contador `consecutiveRestBlocks`):

1. **Atividade (`isWorkout == true` ou `steps > 300`):**
   - Zera `consecutiveRestBlocks`.
   - Com leitura de FC: $\Delta = \min(-0{,}20,\; -0{,}22 \cdot \text{TRIMP}_{5\text{m}})$ — **correção:** atividade leve nunca drena menos que o basal `-0,20`.
   - Sem leitura de FC: fallback seguro $\Delta = -\min(1{,}5,\; 0{,}35 + \text{steps} \cdot 0{,}0012)$.
2. **Estresse Fisiológico Parado (`FC > rhrBase + 20` e `steps < 50`):**
   - Zera `consecutiveRestBlocks`.
   - **Correção do bug `if/else`:** soma o estresse **ao** custo basal:
     $$\Delta = -0{,}20 - 0{,}05 \cdot (\text{FC} - \text{rhrBase} - 20{,}0)$$
     Assim, mesmo na faixa `+20...+24 bpm`, o estresse parado drena estritamente mais que o basal `-0,20`.
3. **Repouso Profundo Sustentado (`FC <= rhrBase + 8` e `steps < 20`):**
   - Incrementa `consecutiveRestBlocks`.
   - Somente após **`>= 4` blocos consecutivos (`>= 20 min`)**:
     - Modo padrão (**`allowAwakeMicroRecharge == false`**): $\Delta = -0{,}05$ (desacelera fortemente a queda, mas **nunca** sobe sem dormir).
     - Modo opcional (**`allowAwakeMicroRecharge == true`**): $\Delta = +0{,}10$ (`+1,2 pt/h`).
   - Antes de 4 blocos consecutivos: $\Delta = -0{,}20$.
4. **Custo Basal Acordado ou Relógio Fora do Pulso (sem FC):**
   - Zera `consecutiveRestBlocks`; $\Delta = -0{,}20$ (`16h` acordado = `192` blocos $\approx -38{,}4\text{ pts}$).

Em cada passo sequencial:
$$\text{level}_t = \text{clamp}(\text{level}_{t-1} + \Delta_t,\;\; 5{,}0,\;\; 100{,}0)$$
- `Charged` e `Drained` contabilizam exclusivamente os deltas **efetivamente aplicados** após saturação no piso `5` e teto `100`.
- `Left` é **estritamente igual** ao `level` do último bloco da `batteryTimeline` (`5...100`).

---

### Fase 3 — RMSSD via `HKHeartbeatSeriesSample` (`RMSSDEngine`)

Para o dia selecionado (e de forma incremental para noites recentes ainda não presentes no `DailySummaryCache`, jamais disparando 90 consultas pesadas na abertura do app):
1. Lê amostras `HKHeartbeatSeriesSample` na janela de sono usando `HKHeartbeatSeriesQuery` (com guarda `hasResumed` contra double-resume).
2. Percorre os batimentos em ordem cronológica:
   - Quando `precededByGap == true`: **quebra a sequência** (não calcula intervalo RR atravessando a lacuna).
   - Calcula intervalos $\text{RR}_k = (t_k - t_{k-1}) \times 1000\text{ ms}$.
   - Descarta qualquer $\text{RR}_k \notin [300,\; 2000]\text{ ms}$ e quebra a sequência adjacente.
   - Entre RRs consecutivos válidos, descarta qualquer diferença sucessiva com $|\text{RR}_i - \text{RR}_{i-1}| / \text{RR}_{i-1} > 0{,}20$ (`> 20%`).
   - Exige **pelo menos `20` diferenças sucessivas válidas**; caso contrário retorna `nil`.
3. Calcula:
   $$\text{RMSSD} = \sqrt{\frac{1}{M}\sum_{j=1}^{M} (\text{RR}_{j} - \text{RR}_{j-1})^2}\quad [\text{ms}]$$
4. Toma a mediana de $\ln(\text{RMSSD})$ das séries válidas da noite e só ativa a fonte **`VFC (RMSSD)`** no cálculo de $z_{\text{HRV}}$ quando o histórico isolado de RMSSD atingir `>= 14` noites válidas.

---

## 6. Zonas Cardíacas (Z1 a Z5)

### Entradas
- Amostras de frequência cardíaca (`bpm`) registradas durante o intervalo do treino (`[startDate, endDate]`), ordenadas cronologicamente.
- **Frequência Cardíaca Máxima configurável (`maxHeartRateBpm`)** em `UserGoals` (padrão: **`190 bpm`**, ajustável entre `120` e `230 bpm` na tela de Perfil/Metas).

### Faixas Percentuais
Com $f = \text{FC} / \text{FC}_{\text{máx}}$:

| Zona | Rótulo | Faixa de `% FC Máx` | Classificação |
| :--- | :--- | :---: | :--- |
| **Z1** | Recuperação | `50–60%` | $f < 0{,}60$ (inclui aquecimento e descanso abaixo de `50%`) |
| **Z2** | Aeróbico Leve | `60–70%` | $0{,}60 \le f < 0{,}70$ |
| **Z3** | Tempo | `70–80%` | $0{,}70 \le f < 0{,}80$ |
| **Z4** | Limiar | `80–90%` | $0{,}80 \le f < 0{,}90$ |
| **Z5** | Máximo | `90–100%+` | $f \ge 0{,}90$ |

### Cálculo de Tempo por Zona e Limite de Lacuna
Para cada amostra $i$ com instante $t_i$ (e $t_{i+1}$ sendo a próxima amostra ou `workoutEnd` na última amostra):

$$\Delta t_i = \min\big(60\text{ s},\; \max(0,\; t_{i+1} - t_i)\big)$$

- O limite máximo de **`60 segundos`** por intervalo impede que uma queda de sinal do sensor óptico (ex.: 5 minutos sem leitura) infle artificialmente o tempo de uma única zona.
- O percentual de cada zona é normalizado sobre o tempo total válido contabilizado:

$$\text{Percentual}_z = \frac{T_z}{\sum_{k=1}^{5} T_k} \times 100\%$$

- **Caso de borda (sem amostras de FC):** retorna as 5 zonas (`Z1` a `Z5`) com faixas de `bpm` calculadas, duração `0h 00m` e `0%` (garantia de zero `NaN`).

---

## 7. Baseline por Esporte e Recuperação Cardíaca

### Baseline por Esporte (Janela de 90 Dias)
- Para um treino alvo de modalidade `activityTypeCode`, o motor filtra treinos anteriores da **mesma modalidade** (`id != target.id`) ocorridos nos **90 dias anteriores** (`target.startDate - 90d <= startDate < target.startDate`).
- **Mínimo obrigatório:** **`3 treinos anteriores`** compatíveis.
  - Se houver `< 3` treinos compatíveis: `hasBaseline = false`, exibindo explicitamente o estado **`"Sem baseline"`** com a contagem atual (`X de 3`).
  - Se houver `>= 3` treinos compatíveis: calcula a média histórica e o delta do treino atual para:
    - **Duração:** $\Delta\% = \frac{\text{duração} - \bar{d}}{\bar{d}} \times 100$
    - **Calorias Ativas:** $\Delta\% = \frac{\text{kcal} - \bar{e}}{\bar{e}} \times 100$
    - **FC Média:** $\Delta\text{bpm} = \text{FC}_{\text{média}} - \overline{\text{FC}}$
    - **Distância (quando aplicável):** $\Delta\% = \frac{\text{dist} - \bar{s}}{\bar{s}} \times 100$
  - Todas as divisões verificam denominador $> 0$ para evitar `NaN` ou `Infinity`.

### Recuperação Cardíaca (1 Minuto Pós-Treino)
1. **Fonte primária (`Apple Saúde (1 min)`):** leitura direta de `HKQuantityType(.heartRateRecoveryOneMinute)` na janela próxima ao encerramento do treino (`[endDate - 1 min, endDate + 15 min]`).
2. **Fallback calculado (`Calculado via FC pós-treino`):** quando não existe amostra nativa de recuperação, o motor busca amostras de `heartRate` nos 2 minutos após o encerramento e estima a queda em `bpm`:
   - $\text{FC}_{\text{fim}}$ = média das amostras em `endDate ± 15 s`
   - $\text{FC}_{+1\text{m}}$ = média das amostras em `(endDate + 60 s) ± 15 s`
   - $\text{Recuperação} = \max(0,\; \text{FC}_{\text{fim}} - \text{FC}_{+1\text{m}})$
3. **Sem leitura:** se não houver amostra nativa nem amostras válidas nas duas janelas pós-treino, retorna `nil` (**`"Sem leitura pós-treino"`**).

---

## 8. Históricos de 7, 30 e 90 Dias e Regra de Tendência

### Preservação de Lacunas (`"Sem dados"`)
- Ao montar séries históricas de `7`, `30` ou `90` dias (`HistoryEngine`), toda a grade cronológica diária é preservada, mas dias sem leitura em sinais fisiológicos (**Sono**, **`VFC (SDNN)`**, **FC no Sono/Repouso**, **Frequência Respiratória**, **Temperatura do Pulso** e **Stress**) permanecem explicitamente como `nil` (**`"Sem dados"`**).
- Esses dias **nunca** são preenchidos com `0`, não entram no cálculo de média/mínimo/máximo e quebram a linha contínua do gráfico para evitar interpolação enganosa em períodos sem uso do relógio.

### Tendência do Período (`trendDeltaText`)
- Divide-se a janela selecionada (`7`, `30` ou `90` dias) em duas metades cronológicas iguais: **metade anterior** ($H_1$) e **metade recente** ($H_2$).
- Calcula-se a média apenas sobre os dias válidos de cada metade ($\bar{x}_{H_1}$ e $\bar{x}_{H_2}$). Quando ambas as metades possuem ao menos 1 dia válido e $|\bar{x}_{H_1}| > 0$:
  $$\Delta\% = \frac{\bar{x}_{H_2} - \bar{x}_{H_1}}{|\bar{x}_{H_1}|} \times 100\%$$
- Para **Temperatura do Pulso**, a tendência é exibida em desvio absoluto ($\bar{x}_{H_2} - \bar{x}_{H_1}$ em `°C`).
- Para **Tags do Journal**, a tendência compara a diferença absoluta de dias marcados entre a metade recente e a metade anterior.
