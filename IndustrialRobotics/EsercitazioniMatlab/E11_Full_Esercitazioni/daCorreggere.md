## 1. Errori veri e regressioni da correggere subito (Alta priorità)

### 1.2 Accento `\hat` finito sopra l'esponente `2` invece che sulla `d` — Pagine 90 e 96

In entrambe le pagine il cappello `^` è renderizzato **sopra l'esponente `2`** (si legge ${}^0 d_{3x}^{\hat{2}} + {}^0 d_{3y}^{\hat{2}}$). In XeLaTeX questo accade quando si scrive `\hat{d^2}` oppure si usa il carattere Unicode combinante `d̂` seguito da `^2`.

* **Pagina 90** (riga sotto `Equazione cos(q2):`):
  * **Sostituire con:**

    ```latex
    d_2^2 \le {}^0\hat{d}_{3x}^{\,2} + {}^0\hat{d}_{3y}^{\,2}
    ```

    *(o, ancora più pulito: `d_2^2 \le ({}^0\hat{d}_{3x})^2 + ({}^0\hat{d}_{3y})^2`)*
* **Pagina 96** (sezione *Singolarità di allineamento sull'asse $z_0$*):
  * **Sostituire con:**

    ```latex
    d_2^2 = {}^0\hat{d}_{3x}^{\,2} + {}^0\hat{d}_{3y}^{\,2}
    ```

    *(o `d_2^2 = ({}^0\hat{d}_{3x})^2 + ({}^0\hat{d}_{3y})^2`)*
* **Nota:** assicurati di usare il comando LaTeX `\hat{d}` (e non il carattere Unicode `d̂`) anche alle pagine **88, 89, 95 e 96**, dove il cappello appare leggermente spostato a destra della lettera `d`.

### 1.5 Commento non aggiornato nel codice — Pagina 37

* **Attuale:** `% Calcolo e stampa matrice numerica totale, posizione e rotazione` *(le 6 istruzioni di `fprintf`/`disp` subito sotto sono ora commentate, quindi non c'è stampa)*.
* **Sostituire con:** `% Calcolo matrice numerica totale, posizione e rotazione (stampa omessa)` *(oppure rimuovere `e stampa`)*.

---

## 2. Imprecisioni residue (testo, notazione e codice MATLAB)

### 2.3 Piccoli miglioramenti di pulizia/robustezza nel codice MATLAB

* **Pagina 67:** la riga `R_bar_calc = transpose(R03_K) * R06_des;` definisce una variabile mai usata né stampata $\to$ rimuoverla (o commentarla/stamparla).
* **Pagine 98–99 (controlli di raggiungibilità Stanford):**
  * Pag. 98: `if d03HatNormSq_num < d2_num^2` $\to$ `if d03HatNormSq_num < d2_num^2 - 1e-9`
  * Pag. 99: `if d2_num^2 > d03_hat_num(1)^2 + d03_hat_num(2)^2` $\to$ `if d2_num^2 > d03_hat_num(1)^2 + d03_hat_num(2)^2 + 1e-9`
  * *Motivo:* esattamente sulla circonferenza singolare $q_3 = 0$ vale $d_2^2 = \hat{d}_{03,x}^2 + \hat{d}_{03,y}^2$; un arrotondamento floating-point di $10^{-16}$ farebbe scattare `error(...)` prima del ramo `if abs(q3_sol) < 1e-6`.
* **Pagine 37, 45, 51, 57:** `A_Num(:,:,i) = subs(A_matrices(:,:,i), symsList, value);` $\to$ uniformare a `double(subs(...))` come già fatto a pag. 25 e 31.
* **Pagina 125:** `fprintf('--------- Configurazione ... ---------', ...)` ha 9 trattini nel codice ma 12 nell'output (`------------ Configurazione ... ------------`).
* **Pagine 143 e 145:** il controllo `if num_steps == 100 && error_norm >= 1e-6` (e `500` a pag. 145) controlla `error_norm` dell'iterazione precedente all'ultimo aggiornamento (non scatta nei casi testati, ma ricalcolare `norm(r_val - fr_fun(...))` sull'ultimo `q_k` prima dell'`if` rende il test esatto al confine).

---

## 3. Rifiniture editoriali, Indice, Grafici e Punteggiatura (Bassa priorità)

### 3.2 Appendici Landscape (Pag. 40, 42, 61 e numeri di pagina)

* A **pag. 40** (`E4.3.A`) e **pag. 42** (`E4.3.C`), la quarta colonna di $^0T_6$ (ovvero $^0p_6$) non usa abbreviazioni $\sigma_i$ ed è scalata a ~3–4 pt risultando quasi illeggibile; anche a **pag. 61** (`E4.6.1.A`) è molto più piccola rispetto alla *stessa identica* matrice impaginata benissimo a **pag. 70** (`E4.6.2.A`) con $\sigma_5, \sigma_6, \sigma_7$. Applicare lo stesso stile di pag. 70 anche a pag. 40, 42 e 61 migliorerebbe drasticamente la leggibilità in stampa.
* Sulle 6 pagine landscape (**40, 41, 42, 61, 62, 70**) non compare il numero di pagina (verifica se intenzionale).
