#!/bin/bash
# Mostra ao vivo (1x por segundo) as últimas 20 linhas do CSV como barras.
# Uso: ./ver_instancias.sh [caminho_do_csv]
CSV="${1:-/home/vlc/logs/stair_step_wave.csv}"

# tr -d '\r' : o csv.writer do Python termina as linhas com \r\n
watch -n 1 "tail -n 20 $CSV | tr -d '\r' | awk -F, '\$2 ~ /^[0-9]+\$/ {printf \"%s %3d \", substr(\$1,12), \$2; for(i=0;i<\$2;i++) printf \"#\"; print \"\"}'"