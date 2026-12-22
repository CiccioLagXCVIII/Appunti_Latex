#!/usr/bin/env bash
# ==============================================================================
# allCompile.sh - Gestore Generico LaTeX (Compila / Pulisci / Sposta PDF)
#   [1] Compilatore e Pulitore interattivo LaTeX
#   [2] Sposta PDF selezionati in Scrivania
# ==============================================================================

set -o pipefail

# Colori per il terminale
C_RESET="\033[0m"
C_RED="\033[1;31m"
C_GREEN="\033[1;32m"
C_YELLOW="\033[1;33m"
C_CYAN="\033[1;36m"
C_DARKCYAN="\033[0;36m"
C_GRAY="\033[0;90m"
C_MAGENTA="\033[1;35m"

# Percorso corrente in cui viene eseguito lo script
WORK_DIR="$(pwd)"

# Rileva automaticamente la cartella Scrivania (Scrivania/Desktop)
get_desktop_dir() {
    local d=""
    if command -v xdg-user-dir >/dev/null 2>&1; then
        d="$(xdg-user-dir DESKTOP)"
    fi
    if [[ -z "$d" || "$d" == "$HOME" ]]; then
        d="$HOME/Scrivania"
    fi
    echo "$d"
}

# ==============================================================================
# MODULO 1: COMPILATORE E PULITORE INTERATTIVO LATEX
# Codici di uscita speciali: 98 = torna subito al menu, 99 = esci dallo script
# ==============================================================================
module_all_compile() {
    (
        set -o pipefail

        local ROOT_PATH="$WORK_DIR"
        local CURRENT_PATH="$ROOT_PATH"

        local TARGET_EXTENSIONS=(
            "pdf" "aux" "log" "synctex.gz" "synctex" "out" "toc"
            "lof" "lot" "bbl" "blg" "fls" "fdb_latexmk" "nav"
            "snm" "vrb" "bcf" "run.xml" "xdv"
        )

        get_latex_engine() {
            local file_path="$1"
            local engine="pdflatex"

            if [ -f "$file_path" ]; then
                local head_lines
                head_lines=$(head -n 35 "$file_path" 2>/dev/null)

                if echo "$head_lines" | grep -Eiq '%\s*!TEX\s+(ts-)?program\s*=\s*xelatex|\\usepackage(\[[^]]*\])?\{fontspec\}|\\usepackage(\[[^]]*\])?\{unicode-math\}'; then
                    engine="xelatex"
                elif echo "$head_lines" | grep -Eiq '%\s*!TEX\s+(ts-)?program\s*=\s*lualatex'; then
                    engine="lualatex"
                fi
            fi

            echo "$engine"
        }

        kill_latex_processes() {
            pkill -9 -x 'pdftex|pdflatex|xelatex|lualatex|latex|texify' 2>/dev/null || true
        }

        local nav_stack=()
        local TARGET_TYPE=""
        local TARGET_PATH=""
        local TARGET_NAME=""

        # --- LOOP DI NAVIGAZIONE INTERATTIVA ---
        while [ -z "$TARGET_TYPE" ]; do
            if [ "$CURRENT_PATH" = "$ROOT_PATH" ]; then
                mapfile -t root_folders < <(find "$CURRENT_PATH" -mindepth 1 -maxdepth 1 -type d \
                    ! -name '.*' ! -name 'node_modules' 2>/dev/null | sort)

                root_tex_files=()
                while IFS= read -r f; do
                    [ -n "$f" ] && grep -q '\\documentclass' "$f" 2>/dev/null && root_tex_files+=("$f")
                done < <(find "$CURRENT_PATH" -mindepth 1 -maxdepth 1 -type f -name '*.tex' 2>/dev/null | sort)

                if [ ${#root_folders[@]} -eq 0 ] && [ ${#root_tex_files[@]} -eq 0 ]; then
                    echo -e "${C_YELLOW}Nessun contenuto compilabile trovato all'interno di '$ROOT_PATH'.${C_RESET}"
                    exit 0
                fi

                echo -e "\n${C_CYAN}=== SELEZIONA LA CARTELLA DI LAVORO O IL FILE ===${C_RESET}"

                declare -a menu_types=()
                declare -a menu_items=()
                r_index=1

                for dir in "${root_folders[@]}"; do
                    echo -e "[$r_index] $(basename "$dir")"
                    menu_types[r_index]="Dir"
                    menu_items[r_index]="$dir"
                    ((r_index++))
                done

                if [ ${#root_tex_files[@]} -gt 0 ]; then
                    echo -e "\n${C_GRAY}--- File .tex Principali ---${C_RESET}"
                    for file in "${root_tex_files[@]}"; do
                        echo -e "[$r_index] [File]     $(basename "$file")"
                        menu_types[r_index]="File"
                        menu_items[r_index]="$file"
                        ((r_index++))
                    done
                fi

                echo -e "\n[A] Tutte Le Cartelle (Ricorsivo)"
                echo -e "[M] Torna Al Menu Principale"
                echo -e "[Q] Esci Dallo Script"

                read -rp $'\nInserisci Numero Corrispondente [oppure A, M o Q]: ' choice
                choice=$(echo "$choice" | tr -d '[:space:]')

                case "$choice" in
                    [Mm])
                        exit 98
                        ;;
                    [Qq])
                        exit 99
                        ;;
                    [Aa])
                        TARGET_TYPE="FolderRecursive"
                        TARGET_PATH="$CURRENT_PATH"
                        TARGET_NAME="Tutte Le Cartelle (Ricorsivo)"
                        ;;
                    ''|*[!0-9]*)
                        echo -e "${C_RED}Selezione non valida. Riprova.${C_RESET}"
                        ;;
                    *)
                        if [ "$choice" -ge 1 ] && [ "$choice" -lt "$r_index" ]; then
                            if [ "${menu_types[choice]}" = "Dir" ]; then
                                nav_stack+=("$CURRENT_PATH")
                                CURRENT_PATH="${menu_items[choice]}"
                            else
                                TARGET_TYPE="SingleFile"
                                TARGET_PATH="${menu_items[choice]}"
                                TARGET_NAME="File: $(basename "${menu_items[choice]}")"
                            fi
                        else
                            echo -e "${C_RED}Selezione fuori intervallo. Riprova.${C_RESET}"
                        fi
                        ;;
                esac
            else
                rel_display="${CURRENT_PATH#"$ROOT_PATH"/}"
                curr_dir_name="$(basename "$CURRENT_PATH")"

                sub_dirs=()
                while IFS= read -r d; do
                    [ -z "$d" ] && continue
                    bname="$(basename "$d")"
                    [[ "$bname" =~ ^\. ]] && continue
                    [ "$bname" = "node_modules" ] && continue
                    [[ "$bname" =~ (^|_)images?($|_) ]] && continue

                    if find "$d" -type f -name '*.tex' -print -quit 2>/dev/null | grep -q .; then
                        sub_dirs+=("$d")
                    fi
                done < <(find "$CURRENT_PATH" -mindepth 1 -maxdepth 1 -type d 2>/dev/null | sort)

                direct_tex_files=()
                while IFS= read -r f; do
                    [ -n "$f" ] && grep -q '\\documentclass' "$f" 2>/dev/null && direct_tex_files+=("$f")
                done < <(find "$CURRENT_PATH" -mindepth 1 -maxdepth 1 -type f -name '*.tex' 2>/dev/null | sort)

                echo -e "\n${C_DARKCYAN}Percorso: $rel_display${C_RESET}"
                echo -e "${C_CYAN}=== COSA VUOI ELABORARE? ===${C_RESET}"
                echo -e "[A] Tutta La Cartella '$curr_dir_name' (Ricorsivo)"

                declare -a sub_menu_types=()
                declare -a sub_menu_items=()
                opt_index=1

                if [ ${#sub_dirs[@]} -gt 0 ]; then
                    echo -e "\n${C_GRAY}--- Sottocartelle Disponibili ---${C_RESET}"
                    for sd in "${sub_dirs[@]}"; do
                        echo -e "[$opt_index] [Cartella] $(basename "$sd")"
                        sub_menu_types[opt_index]="Dir"
                        sub_menu_items[opt_index]="$sd"
                        ((opt_index++))
                    done
                fi

                if [ ${#direct_tex_files[@]} -gt 0 ]; then
                    echo -e "\n${C_GRAY}--- File .tex Compilabili ---${C_RESET}"
                    for tf in "${direct_tex_files[@]}"; do
                        echo -e "[$opt_index] [File]     $(basename "$tf")"
                        sub_menu_types[opt_index]="File"
                        sub_menu_items[opt_index]="$tf"
                        ((opt_index++))
                    done
                fi

                echo -e "\n[I] Torna Indietro"
                echo -e "[M] Torna Al Menu Principale"
                echo -e "[Q] Esci Dallo Script"

                read -rp $'\nInserisci Opzione [A, Numero, I, M o Q]: ' sub_choice
                sub_choice=$(echo "$sub_choice" | tr -d '[:space:]')

                case "$sub_choice" in
                    [Mm])
                        exit 98
                        ;;
                    [Qq])
                        exit 99
                        ;;
                    [Ii])
                        if [ ${#nav_stack[@]} -gt 0 ]; then
                            CURRENT_PATH="${nav_stack[-1]}"
                            unset 'nav_stack[${#nav_stack[@]}-1]'
                        else
                            CURRENT_PATH="$ROOT_PATH"
                        fi
                        ;;
                    [Aa])
                        TARGET_TYPE="FolderRecursive"
                        TARGET_PATH="$CURRENT_PATH"
                        TARGET_NAME="Cartella: $curr_dir_name (Ricorsivo)"
                        ;;
                    ''|*[!0-9]*)
                        echo -e "${C_RED}Selezione non valida. Riprova.${C_RESET}"
                        ;;
                    *)
                        if [ "$sub_choice" -ge 1 ] && [ "$sub_choice" -lt "$opt_index" ]; then
                            if [ "${sub_menu_types[sub_choice]}" = "Dir" ]; then
                                nav_stack+=("$CURRENT_PATH")
                                CURRENT_PATH="${sub_menu_items[sub_choice]}"
                            else
                                TARGET_TYPE="SingleFile"
                                TARGET_PATH="${sub_menu_items[sub_choice]}"
                                TARGET_NAME="File: $(basename "${sub_menu_items[sub_choice]}")"
                            fi
                        else
                            echo -e "${C_RED}Selezione fuori intervallo. Riprova.${C_RESET}"
                        fi
                        ;;
                esac
            fi
        done

        echo -e "\n${C_GREEN}Hai Selezionato: $TARGET_NAME${C_RESET}"

        # --- SELEZIONE OPERAZIONE ---
        echo -e "\n${C_CYAN}=== SELEZIONA L'OPERAZIONE DA ESEGUIRE ===${C_RESET}"
        if [ "$TARGET_TYPE" = "SingleFile" ]; then
            echo "[1] Cancella I File Ausiliari E Il PDF Di Questo Documento"
            echo "[2] Ricompila Solo Questo File .tex"
            echo "[3] Entrambi (Cancella E Poi Ricompila)"
        else
            echo "[1] Cancella I PDF E I File Ausiliari Generati Da LaTeX"
            echo "[2] Ricompila Solo I File .tex"
            echo "[3] Entrambi (Cancella E Poi Ricompila)"
        fi
        echo "[M] Annulla E Torna Al Menu Principale"

        read -rp $'\nInserisci l\'opzione [1, 2, 3 o M]: ' action_choice
        action_choice=$(echo "$action_choice" | tr -d '[:space:]')

        local DO_CLEAN=false
        local DO_COMPILE=false

        case "$action_choice" in
            1) DO_CLEAN=true ;;
            2) DO_COMPILE=true ;;
            3) DO_CLEAN=true; DO_COMPILE=true ;;
            [Mm]) exit 98 ;;
            *) echo -e "${C_RED}Opzione non valida.${C_RESET}"; exit 1 ;;
        esac

        echo -e "\n${C_YELLOW}--- Terminazione Eventuali Processi LaTeX Appesi In Background... ---${C_RESET}"
        kill_latex_processes

        # --- FASE DI PULIZIA ---
        if [ "$DO_CLEAN" = true ]; then
            echo -e "\n${C_MAGENTA}--- Ricerca Dei File Generati Da LaTeX In Corso... ---${C_RESET}"
            local files_to_delete=()

            if [ "$TARGET_TYPE" = "SingleFile" ]; then
                dir_name="$(dirname "$TARGET_PATH")"
                base_name="$(basename "$TARGET_PATH" .tex)"

                while IFS= read -r file; do
                    [ -n "$file" ] && files_to_delete+=("$file")
                done < <(find "$dir_name" -maxdepth 1 -type f -name "${base_name}*.synctex*(busy)" 2>/dev/null)

                for ext in "${TARGET_EXTENSIONS[@]}"; do
                    candidate="$dir_name/$base_name.$ext"
                    [ -f "$candidate" ] && files_to_delete+=("$candidate")
                done
            else
                while IFS= read -r f; do
                    [ -z "$f" ] && continue
                    f_dir="$(dirname "$f")"
                    f_file="$(basename "$f")"

                    if [[ "$f_file" =~ \.synctex.*\(busy\)$ ]]; then
                        files_to_delete+=("$f")
                        continue
                    fi

                    for ext in "${TARGET_EXTENSIONS[@]}"; do
                        if [[ "$f_file" == *."$ext" ]]; then
                            name_no_ext="${f_file%."$ext"}"
                            if [ -f "$f_dir/$name_no_ext.tex" ]; then
                                files_to_delete+=("$f")
                                break
                            fi
                        fi
                    done
                done < <(find "$TARGET_PATH" -type f 2>/dev/null)
            fi

            if [ ${#files_to_delete[@]} -gt 0 ]; then
                echo -e "${C_MAGENTA}Trovati ${#files_to_delete[@]} File Generati Da .tex. Eliminazione In Corso...${C_RESET}"
                for f in "${files_to_delete[@]}"; do
                    rm -f "$f" 2>/dev/null
                    echo -e "  ${C_GRAY}Rimosso: $(basename "$f")${C_RESET}"
                done
                echo -e "${C_GREEN}Pulizia Completata Con Successo!${C_RESET}\n"
            else
                echo -e "${C_GRAY}Nessun File Generato Da .tex Trovato Da Rimuovere.${C_RESET}\n"
            fi
        fi

        # --- FASE DI COMPILAZIONE ---
        if [ "$DO_COMPILE" = true ]; then
            local files_to_compile=()

            if [ "$TARGET_TYPE" = "SingleFile" ]; then
                files_to_compile+=("$TARGET_PATH")
            else
                while IFS= read -r f; do
                    [ -n "$f" ] && files_to_compile+=("$f")
                done < <(find "$TARGET_PATH" -type f -name '*.tex' 2>/dev/null | sort)
            fi

            if [ ${#files_to_compile[@]} -eq 0 ]; then
                echo -e "${C_GRAY}Nessun File .tex Trovato Nel Percorso Selezionato.${C_RESET}"
            else
                echo -e "\n${C_YELLOW}Trovati ${#files_to_compile[@]} File .tex Da Analizzare...${C_RESET}"

                for file in "${files_to_compile[@]}"; do
                    f_name="$(basename "$file")"
                    f_dir="$(dirname "$file")"

                    if ! grep -q '\\documentclass' "$file" 2>/dev/null; then
                        echo -e "\n${C_GRAY}[SALTATO] $f_name (Frammento privo di \\documentclass)${C_RESET}"
                        continue
                    fi

                    engine="$(get_latex_engine "$file")"

                    if ! command -v "$engine" &>/dev/null; then
                        echo -e "\n${C_RED}ERRORE: Motore '$engine' non installato sul sistema!${C_RESET}"
                        echo -e "${C_YELLOW}Installa TeX Live con: sudo apt install texlive-latex-extra texlive-xetex${C_RESET}"
                        continue
                    fi

                    echo -e "\n${C_GRAY}==================================================${C_RESET}"
                    echo -e "${C_CYAN}Compilando: $f_name [Motore: $engine]${C_RESET}"
                    echo -e "${C_GRAY}Cartella:   $f_dir${C_RESET}"
                    echo -e "${C_GRAY}==================================================${C_RESET}"

                    (
                        cd "$f_dir" || exit 1

                        if "$engine" -synctex=1 -interaction=nonstopmode -halt-on-error -file-line-error "$f_name" </dev/null >/dev/null 2>&1; then
                            if "$engine" -synctex=1 -interaction=nonstopmode -halt-on-error -file-line-error "$f_name" </dev/null >/dev/null 2>&1; then
                                echo -e "${C_GREEN}OK: Compilazione Di $f_name Eseguita ($engine - Indice e SyncTeX aggiornati).${C_RESET}"
                            else
                                echo -e "${C_RED}ERRORE: 2a Passata Di $f_name Fallita ($engine).${C_RESET}"
                                exit 1
                            fi
                        else
                            echo -e "${C_RED}ERRORE: Compilazione Di $f_name Fallita ($engine).${C_RESET}"

                            log_file="${f_name%.tex}.log"
                            if [ -f "$log_file" ]; then
                                echo -e "${C_YELLOW}Dettaglio errori rilevati nel log:${C_RESET}"
                                grep -E -A 2 '^(!|[^:]+:[0-9]+:|Error [0-9]+)' "$log_file" | head -n 15
                            fi

                            kill_latex_processes
                            rm -f ./*.synctex*\(busy\)* 2>/dev/null
                            exit 1
                        fi
                    )
                done
            fi
        fi

        echo -e "\n${C_YELLOW}Processo Completato!${C_RESET}"
    )
}

# ==============================================================================
# MODULO 2: SPOSTA PDF SELEZIONATI IN SCRIVANIA (GENERICO / RICORSIVO)
# ==============================================================================
module_move_pdfs() {
    (
        set -uo pipefail

        local SEARCH_DIR="$WORK_DIR"
        local DESKTOP_DIR
        DESKTOP_DIR="$(get_desktop_dir)"

        echo -e "\n${C_CYAN}=== SPOSTA PDF IN SCRIVANIA ===${C_RESET}"
        echo -e "${C_GRAY}Cartella analizzata: $SEARCH_DIR${C_RESET}"
        echo -e "${C_GRAY}Destinazione:        $DESKTOP_DIR${C_RESET}"

        if [[ ! -d "$DESKTOP_DIR" ]]; then
            echo -e "${C_RED}[ERRORE] Scrivania non trovata: $DESKTOP_DIR${C_RESET}" >&2
            exit 1
        fi

        # Trova ricorsivamente tutti i PDF escludendo cartelle nascoste e node_modules
        local -a pdf_files=()
        mapfile -d '' -t pdf_files < <(
            find "$SEARCH_DIR" -mindepth 1 \
                \( -type d \( -name '.*' -o -name 'node_modules' \) -prune \) -o \
                \( -type f -iname '*.pdf' -print0 \) 2>/dev/null \
            | LC_ALL=C sort -z -V
        )

        local total="${#pdf_files[@]}"
        if (( total == 0 )); then
            echo -e "\n${C_YELLOW}Nessun file PDF trovato in '$SEARCH_DIR'.${C_RESET}"
            exit 0
        fi

        echo -e "\n${C_CYAN}--- PDF Trovati ($total) ---${C_RESET}"
        for i in "${!pdf_files[@]}"; do
            local idx=$((i + 1))
            local f="${pdf_files[$i]}"
            local rel="${f#"$SEARCH_DIR"/}"
            local tex="${f%.*}.tex"
            local warn=""

            if [[ -f "$tex" && "$tex" -nt "$f" ]]; then
                warn=" ${C_YELLOW}[.tex più recente]${C_RESET}"
            fi

            echo -e "  [$idx] $rel$warn"
        done

        echo -e "\n  [A] Sposta Tutti I PDF"
        echo -e "  [M] Torna Al Menu Principale"
        echo -e "  [Q] Esci Dallo Script"

        # Loop di selezione (accetta es. "1, 2, 5", "1 3-5", "A", "M", "Q")
        local -a selected_indices=()
        while true; do
            read -rp $'\nInserisci i numeri da spostare (es. 1, 2, 5 oppure A/M/Q): ' selection
            selection="$(echo "$selection" | xargs)"

            case "$selection" in
                '')
                    echo -e "${C_RED}Nessuna selezione inserita. Riprova.${C_RESET}"
                    continue
                    ;;
                [Mm])
                    exit 98
                    ;;
                [Qq])
                    exit 99
                    ;;
                [Aa])
                    selected_indices=()
                    for (( n=1; n<=total; n++ )); do
                        selected_indices+=("$n")
                    done
                    break
                    ;;
            esac

            local cleaned="${selection//,/ }"
            local -a tokens=()
            read -r -a tokens <<< "$cleaned"

            selected_indices=()
            declare -A seen=()
            local valid=true

            for tok in "${tokens[@]}"; do
                if [[ "$tok" =~ ^[0-9]+-[0-9]+$ ]]; then
                    local start="${tok%-*}"
                    local end="${tok#*-}"
                    if (( start < 1 || end > total || start > end )); then
                        echo -e "${C_RED}Intervallo non valido: '$tok' (ammesso 1-$total).${C_RESET}"
                        valid=false
                        break
                    fi
                    for (( n=start; n<=end; n++ )); do
                        if [[ -z "${seen[$n]:-}" ]]; then
                            seen[$n]=1
                            selected_indices+=("$n")
                        fi
                    done
                elif [[ "$tok" =~ ^[0-9]+$ ]]; then
                    if (( tok < 1 || tok > total )); then
                        echo -e "${C_RED}Numero fuori intervallo: '$tok' (ammesso 1-$total).${C_RESET}"
                        valid=false
                        break
                    fi
                    if [[ -z "${seen[$tok]:-}" ]]; then
                        seen[$tok]=1
                        selected_indices+=("$tok")
                    fi
                else
                    echo -e "${C_RED}Valore non valido: '$tok'. Usa numeri separati da virgola o spazio (es. 1, 2, 5).${C_RESET}"
                    valid=false
                    break
                fi
            done

            if [[ "$valid" == true && ${#selected_indices[@]} -gt 0 ]]; then
                break
            fi
        done

        echo ""
        local spostati=0
        for num in "${selected_indices[@]}"; do
            local src="${pdf_files[$((num - 1))]}"
            local fname src_dir
            fname="$(basename "$src")"
            src_dir="$(dirname "$src")"

            if [[ "$src_dir" == "$DESKTOP_DIR" ]]; then
                echo -e "${C_YELLOW}[--] Già in Scrivania (saltato): $fname${C_RESET}"
                continue
            fi

            # Cambia "mv -f" in "cp -pf" se preferisci copiare invece di spostare
            if mv -f -- "$src" "$DESKTOP_DIR/$fname"; then
                echo -e "${C_GREEN}[OK] Spostato: $fname -> $DESKTOP_DIR${C_RESET}"
                spostati=$((spostati + 1))
            else
                echo -e "${C_RED}[ERRORE] Spostamento fallito: $src${C_RESET}" >&2
            fi
        done

        echo -e "\n${C_GREEN}Fatto: $spostati/${#selected_indices[@]} PDF spostati in Scrivania.${C_RESET}"
    )
}

# ==============================================================================
# MENU PRINCIPALE
# ==============================================================================
while true; do
    echo -e "\n${C_CYAN}======================================================${C_RESET}"
    echo -e "${C_CYAN}            GESTORE LATEX - MENU PRINCIPALE           ${C_RESET}"
    echo -e "${C_CYAN}======================================================${C_RESET}"
    echo -e "${C_GRAY}  Cartella attiva: $WORK_DIR${C_RESET}\n"
    echo -e "  [1] Compila / Pulisci File LaTeX"
    echo -e "  [2] Sposta PDF Selezionati In Scrivania"
    echo -e "  [Q] Esci"

    read -rp $'\nSeleziona un\'operazione [1, 2 o Q]: ' main_choice
    main_choice=$(echo "$main_choice" | tr -d '[:space:]')

    rc=0
    case "$main_choice" in
        1)
            module_all_compile
            rc=$?
            ;;
        2)
            module_move_pdfs
            rc=$?
            ;;
        [Qq])
            echo -e "${C_GRAY}Uscita dallo script.${C_RESET}"
            exit 0
            ;;
        *)
            echo -e "${C_RED}Scelta non valida. Riprova.${C_RESET}"
            continue
            ;;
    esac

    if [ "$rc" -eq 99 ]; then
        echo -e "${C_GRAY}Uscita dallo script.${C_RESET}"
        exit 0
    elif [ "$rc" -ne 98 ]; then
        read -rp $'\nPremi INVIO per tornare al menu principale...' _
    fi
done
