# Fórmulas e Motores Biométricos do VitalPulse

> **Aviso de Transparência:** Todas as pontuações, índices e faixas calculados pelo VitalPulse são **aproximações próprias e transparentes** baseadas em literatura pública de fisiologia do exercício e variabilidade da frequência cardíaca. Eles **não replicam algoritmos proprietários** de terceiros — portanto, não espere que os números coincidam com Whoop, Garmin, Oura ou Apple. O aplicativo exibe, em cada cartão, o detalhamento exato das entradas usadas no cálculo (**"Entradas usadas"**).

Todas as durações são exibidas no padrão `Xh YYm` e a variabilidade cardíaca é sempre rotulada como **`VFC (SDNN)`** (desvio-padrão dos intervalos NN em milissegundos, conforme gravado pelo Apple HealthKit).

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

## 5. Bateria Corporal (`Charged`, `Drained`, `Left` de 0–100)

### Ponto de Partida (`startLevel`)
- Recupera o `Left` final do dia anterior no cache local (`DailySummaryCache`), limitado a `[5, 95]`.
- No primeiro dia (sem cache do dia anterior), usa fallback **`50`**.

### Recarga (`Charged`)
1. **Recarga Noturna pelo Sono:** $\text{SleepScore} \times 0{,}55$ (0 se não houver sono registrado).
2. **Ajuste Fisiológico ($\pm 10\text{ pts}$):**
   - `VFC (SDNN)` vs. baseline: $\text{clamp}(((\text{VFC} - \text{VFC}_{\text{base}})/\max(15, \text{VFC}_{\text{base}})) \cdot 12,\; -6,\; +6)$
   - FC em Repouso vs. baseline: $\text{clamp}(((\text{FCR}_{\text{base}} - \text{FCR})/10) \cdot 6,\; -4,\; +4)$
3. **Micro-recargas de Descanso Diurno:** `+0,8 pts` por bloco de 30 min fora do sono com stress `< 25` (máximo `+10 pts`).

### Drenagem (`Drained`)
1. **Carga de Treinos:** $\min(45,\; \text{DailyLoad} \times 0{,}35)$.
2. **Stress Diurno (blocos válidos fora do sono):**
   - Stress alto (`>= 60`): `1,60 pts` / bloco
   - Stress moderado (`35–59`): `0,85 pts` / bloco
   - Stress leve (`25–34`): `0,25 pts` / bloco

### Saldo Atual (`Left`) e Curva 24h
$$\text{Left} = \text{clamp}(\text{startLevel} + \text{Charged} - \text{Drained},\; 0,\; 100)$$

A curva `batteryTimeline` distribui a recarga noturna pelos blocos do sono e aplica drenagens de treinos e stress bloco a bloco (de 30 em 30 min), sempre respeitando o clamping `[0, 100]`.
