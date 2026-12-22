# Appunti Universitari in LaTeX

Raccolta di appunti universitari scritti in LaTeX, organizzati per materia in cartelle indipendenti nella root del repository. I sorgenti `.tex` sono redatti prevalentemente in italiano con classe `article` (ad eccezione di un modulo in `report`) e utilizzano uno script Bash interattivo per la compilazione, la pulizia dei file generati e lo spostamento dei PDF compilati.

---

## Struttura del repository e corsi inclusi

```text
.
├── DeepLearningAndRobotPerception/
├── InformationAndEstimationTheory/
├── NonLinearAndRobustControl/
├── VirtualNetworksAndCloudComputing/
├── .gitignore
├── .prettierrc.json
├── cspell.json
├── manageLatex.sh
├── package.json
└── README.md
```

### Riepilogo dei corsi

| Cartella | File `.tex` presenti | Stato attuale |
| --- | :---: | --- |
| `DeepLearningAndRobotPerception/` | 14 | Moduli numerati da `01)` a `15)` (con `06)` assente) |
| `InformationAndEstimationTheory/` | 0 | Cartella presente ma attualmente vuota |
| `NonLinearAndRobustControl/` | 1 | Dispensa sulla vettorizzazione di equazioni matriciali lineari |
| `VirtualNetworksAndCloudComputing/` | 7 | Moduli numerati da `1)` a `4)` (con sottomoduli `2.x` e `3.x`) |

### Dettaglio dei moduli per corso

#### `DeepLearningAndRobotPerception`

| File | Argomenti principali (da sezioni `.tex`) |
| --- | --- |
| `01) Introduction.tex` | Informazioni generali sul corso, introduzione alla visione artificiale, visione umana |
| `02) Image Filtering.tex` | Elaborazione e filtraggio delle immagini, operatori puntuali e locali, riduzione del rumore |
| `03) Image Feature.tex` | Rilevamento e corrispondenza di caratteristiche (feature), motivazioni e sfide |
| `04) Image Descriptor And Feature Matching.tex` | Proprietà e matching di feature, rilevatore di Harris e proprietà di invarianza |
| `05) Image Transforms.tex` | Allineamento e warping di immagini, trasformazioni parametriche globali |
| `07) Image Formation And Epipolar Geometry.tex` | Geometria epipolare, ottica fisica e lenti, modellizzazione matematica e geometria proiettiva |
| `08) Visual Odometry And Visual SLAM.tex` | Introduzione e formulazione matematica dell'odometria visuale, pipeline e trattamento delle feature |
| `09) Introduction To ML For Computer Vision.tex` | Machine Learning per la Computer Vision, applicazioni su feature locali, compiti semantici |
| `10) Early Stopping Batch Epoch.tex` | Regolarizzazione tramite early stopping, configurazione di batch ed epoche |
| `11) Convolutional Neural Networks.tex` | Introduzione al Deep Learning, reti feedforward, confronto tra reti deep e shallow |
| `12) Recurrent Neural Network.tex` | Reti neurali ricorrenti (Vanilla RNN), backpropagation through time (BPTT) |
| `13) CNN - Unsupervised Applications.tex` | Applicazioni non supervisionate delle CNN, autoencoder, GAN |
| `14) Attention Mechanism And Transformer.tex` | Modelli Sequence-to-Sequence con RNN, meccanismo di attenzione e image captioning |
| `15) Reinforcement Learning.tex` | Fondamenti di Reinforcement Learning, policy e funzioni di valore ottime, Value/Policy Iteration (`\documentclass{report}`) |

#### `InformationAndEstimationTheory`

Cartella predisposta nella root del repository ma attualmente priva di file `.tex`.

#### `NonLinearAndRobustControl`

| File | Argomenti principali (da titolo e sezioni `.tex`) |
| --- | --- |
| `2) Handout Vectorization.tex` | Risoluzione di uguaglianze matriciali lineari tramite vettorizzazione e teoria dei sistemi lineari |

#### `VirtualNetworksAndCloudComputing`

| File | Argomenti principali (da sezioni `.tex`) |
| --- | --- |
| `1) Ripasso Networking IP E Sicurezza.tex` | Modelli di riferimento, tecnologia Ethernet, livello data link, indirizzamento MAC e inoltro |
| `2.1) Cloud Computing.tex` | Fondamenti del Cloud Computing, modelli di servizio e matrice di responsabilità, maturità SaaS |
| `2.2) Cloud Computing.tex` | Token JWS in Keystone, confronto tra formati di token, autenticazione e autorizzazione in OpenStack |
| `3.1) Orchestrazione Delle Risorse In Sistemi Distribuiti.tex` | Introduzione a containerizzazione e Kubernetes, architettura del cluster, container runtime e CRI |
| `3.2) Kubernetes Journey.tex` | Implementazione del cluster Kubernetes, funzionalità aggiuntive e Load Balancer |
| `3.3) Orchestrazione Delle Risorse In Sistemi Distribuiti.tex` | Evoluzione verso il serverless, Serverless Compute Manifesto, casi d'uso e analisi comparativa |
| `4) Processi Markoviani E Teoria Delle Code.tex` | Motivazioni ingegneristiche nel Cloud Computing, modello astratto di sistema di servizio, legge di Little e stabilità |

---

## Prerequisiti

- **Ambiente Unix/Linux con Bash** (`#!/usr/bin/env bash`) per eseguire `manageLatex.sh`, insieme ai comandi standard `find`, `grep`, `sort` e `pkill`. Per il rilevamento automatico della cartella Scrivania è usato `xdg-user-dir` (con fallback a `$HOME/Scrivania`).
- **Distribuzione LaTeX (TeX Live)** con almeno i compilatori richiesti dai file `.tex`:
  - `pdflatex` (motore predefinito usato dallo script e compatibile con tutti i `.tex` attualmente presenti);
  - `xelatex` e `lualatex` (supportati dallo script se dichiarati nell'intestazione del file).
  - Su distribuzioni Debian/Ubuntu il messaggio diagnostico di `manageLatex.sh` suggerisce:

    ```bash
    sudo apt install texlive-latex-extra texlive-xetex
    ```

- **Node.js e npm/npx** (opzionali, per la formattazione automatica dei sorgenti `.tex` con Prettier tramite `package.json`).
- **CSpell** (opzionale, non elencato in `package.json`; utilizzabile se installato globalmente o tramite integrazione nell'editor per sfruttare `cspell.json`).

---

## Utilizzo di `manageLatex.sh`

`manageLatex.sh` è uno script Bash **interattivo** (non accetta flag o argomenti da riga di comando) che opera a partire dalla directory corrente (`WORK_DIR="$(pwd)"`). Va quindi eseguito dalla root del repository:

```bash
./manageLatex.sh
```

Se il file non avesse permessi di esecuzione:

```bash
chmod +x manageLatex.sh
bash manageLatex.sh
```

### Menu principale

- **`[1] Compila / Pulisci File LaTeX`**: avvia un menu di navigazione tra le cartelle del repository (escludendo cartelle nascoste, `node_modules` e sottocartelle immagini che corrispondono al pattern `(^|_)images?($|_)`). Permette di scegliere un singolo file `.tex` compilabile (contenente `\documentclass`) oppure un'intera cartella in modalità ricorsiva (`[A]`), e quindi di selezionare una delle tre operazioni:
  1. **Pulizia**: elimina i file generati per estensione (`pdf`, `aux`, `log`, `synctex.gz`, `synctex`, `out`, `toc`, `lof`, `lot`, `bbl`, `blg`, `fls`, `fdb_latexmk`, `nav`, `snm`, `vrb`, `bcf`, `run.xml`, `xdv`) ed eventuali `*.synctex*(busy)`. In modalità ricorsiva rimuove soltanto gli artefatti affiancati da un file `<nome>.tex` omonimo.
  2. **Compilazione**: ignora eventuali frammenti privi di `\documentclass`, seleziona il motore LaTeX ispezionando le prime 35 righe del file (`xelatex` in presenza di `% !TEX program = xelatex`, `\usepackage{fontspec}` o `\usepackage{unicode-math}`; `lualatex` in presenza di `% !TEX program = lualatex`; altrimenti `pdflatex`) ed esegue **due passate** con:

     ```text
     -synctex=1 -interaction=nonstopmode -halt-on-error -file-line-error
     ```

     In caso di errore stampa le prime 15 righe rilevanti estratte dal file `.log`. Lo script non invoca `bibtex` né `biber`.
  3. **Entrambi**: esegue la pulizia e subito dopo la ricompilazione.

  Prima delle fasi di pulizia o compilazione termina eventuali processi LaTeX residui (`pdftex`, `pdflatex`, `xelatex`, `lualatex`, `latex`, `texify`) tramite `pkill`. Per la navigazione sono disponibili `[I]` (torna indietro), `[M]` (menu principale) e `[Q]` (uscita).

- **`[2] Sposta PDF Selezionati In Scrivania`**: ricerca ricorsivamente tutti i file `.pdf` nella cartella attiva (escludendo cartelle nascoste e `node_modules`), segnala con `[.tex più recente]` i PDF la cui data di modifica è precedente a quella del sorgente `.tex` omonimo, e accetta selezioni singole, liste separate da virgola/spazio o intervalli (es. `1, 2, 5`, `1 3-5`, oppure `A` per tutti). I file scelti vengono spostati con `mv -f` nella directory restituita da `xdg-user-dir DESKTOP` (o `$HOME/Scrivania` come fallback).
- **`[Q] Esci`**: chiude lo script.

> **Attenzione:** il modulo `[2]` esclude solo cartelle nascoste (`.*`) e `node_modules`; se in futuro vengono salvati grafici vettoriali PDF dentro `Images/` o `*_Images/`, questi compariranno nell'elenco e verrebbero spostati se selezionati (o scegliendo `[A]`).

---

## Formattazione e controllo ortografico

### Prettier (LaTeX)

La formattazione è configurata tramite `package.json` (`devDependencies`: `prettier` `^3.8.1`, `prettier-plugin-latex` `^2.0.1`) e `.prettierrc.json`:

- `plugins`: `["prettier-plugin-latex"]`
- `tabWidth`: `2`
- `printWidth`: `80`
- `useTabs`: `false`
- `latex.alignEnvironments`: `array`, `matrix`, `pmatrix`, `bmatrix`, `eqnarray`, `align`, `align*`, `aligned`, `alignat`, `tabular`, `tabularx`

`package.json` non definisce script npm personalizzati. Dopo aver installato le dipendenze con `npm install`, Prettier può essere invocato tramite `npx`:

```bash
# Verifica la formattazione dei sorgenti LaTeX
npx prettier --check "**/*.tex"

# Applica la formattazione a tutti i sorgenti LaTeX
npx prettier --write "**/*.tex"

# Applica la formattazione a un singolo file
npx prettier --write "NonLinearAndRobustControl/2) Handout Vectorization.tex"
```

### CSpell

Il controllo ortografico è configurato in `cspell.json` (versione schema `0.2`):

- **Lingue**: `en,it` (`allowCompoundWords: true`).
- **Pattern ignorati (`ignoreRegExpList`)**: comandi LaTeX (`\comando`), matematica inline `$...$` e in blocco `\[...\]`, ambienti letterali/codice (`matlabcode`, `matlaboutput`, `matlabsymbolicoutput`, `lstlisting`, `verbatim`, `alltt`), identificatori con underscore e pedici `q_{...}`.
- **Dizionario personalizzato (`words`)**: elenco di termini tecnici italiani e inglesi specifici della raccolta.

`cspell` non è dichiarato in `package.json`; se installato globalmente (o eseguito via `npx`), può essere lanciato sui sorgenti con:

```bash
cspell "**/*.tex"
```

---

## Convenzioni del repository

- **Nomi dei file**: i documenti dei corsi seguono lo schema `<numero>) <Titolo>.tex` (con eventuali sottomoduli `<N>.<M>)`). Poiché i nomi contengono spazi e parentesi, nei comandi da terminale conviene racchiudere sempre i percorsi tra virgolette.
- **Gestione delle immagini (`\graphicspath`)**: i file `.tex` dichiarano percorsi relativi alla sottocartella `./Images/` (es. `./Images/` in `NonLinearAndRobustControl`, oppure sottocartelle per modulo come `./Images/Introduction/` in `DeepLearningAndRobotPerception` e `./Images/CloudComputing/` in `VirtualNetworksAndCloudComputing`). Le immagini non sono ignorate globalmente dal repository.
- **Politica `.gitignore`**:
  - **Output compilati ignorati con eccezione per la grafica vettoriale**: `*.pdf`, `*.dvi`, `*.xdv`, `*-converted-to.*` e `latex.out/` sono ignorati, ad eccezione dei PDF tracciati dentro `!**/Images/**/*.pdf` e `!**/*_Images/**/*.pdf`.
  - **File ausiliari LaTeX ignorati**: artifact di compilazione, log, indici, glossari, file SyncTeX, bibliografia (BibTeX/BibLaTeX/Biber), file Beamer e file temporanei di pacchetti speciali (`_minted*`, `*.pyg`, TikZ externalize).
  - **Ambiente locale e temporanei ignorati**: dipendenze Node.js, cache Python/file temporanei MATLAB (`*.asv`), configurazioni locali di editor/strumenti di supporto, backup, archivi e file di sistema (`Thumbs.db`, `.DS_Store`, `desktop.ini`).
