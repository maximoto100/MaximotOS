#!/bin/bash
# MaximotOS - Instalar la consola "Maximoto Games"
# Agrega Maximoto Games al menu como una consola mas, con los juegos de /roms/maximotogames.
#
# Por que se cambian las plantillas: el menu de esta consola (EmulationStation de ArkOS)
# al arrancar copia una plantilla encima de es_systems.cfg segun cuantas memorias tenga
# (es_systems.cfg.sd1 = una, .sd2 = dos, .dual). Si solo se cambia es_systems.cfg, la
# siguiente vez que arranca el menu se pierde. Por eso la consola se agrega UNA vez en el
# archivo y en sus plantillas. No queda nada corriendo.
#
# Guarda una copia de cada archivo antes de cambiarlo (.antes-maximoto-games).
# Se puede correr varias veces: si ya esta, no cambia nada.
if [ "$(id -u)" -ne 0 ]; then exec sudo -- "$0" "$@"; fi

LOG=/roms/maximot-logs/instalar-maximoto-games.txt
mkdir -p /roms/maximot-logs /roms/maximotogames
exec > >(tee "$LOG") 2>&1
printf "\033c" > /dev/tty1 2>/dev/null
echo "Instalando Maximoto Games..." > /dev/tty1 2>/dev/null
date

# Quitar el arreglo anterior (servicio que la volvia a poner en cada arranque): ya no hace falta
if [ -f /etc/systemd/system/emulationstation.service.d/maximot-menu.conf ]; then
  rm -f /etc/systemd/system/emulationstation.service.d/maximot-menu.conf
  rmdir /etc/systemd/system/emulationstation.service.d 2>/dev/null
  rm -f /usr/local/bin/maximot-menu.sh
  systemctl daemon-reload
  echo "Quitado el servicio anterior maximot-menu."
fi

echo "-- quien copia las plantillas (textos dentro del programa del menu):"
grep -ao 'es_systems[A-Za-z0-9_./-]*' /usr/bin/emulationstation/emulationstation 2>/dev/null | sort -u

CAMBIADOS=0; LISTOS=0
for CFG in /etc/emulationstation/es_systems.cfg /etc/emulationstation/es_systems.cfg.sd1 /etc/emulationstation/es_systems.cfg.sd2 /etc/emulationstation/es_systems.cfg.dual /etc/emulationstation/es_systems.cfg.rk3326 /usr/local/bin/es_systems.cfg /usr/local/bin/es_systems.cfg.single /usr/local/bin/es_systems.cfg.dual; do
  [ -f "$CFG" ] || continue
  grep -q '<name>ports</name>' "$CFG" || { echo "$CFG: sin consola ports, se deja igual"; continue; }
  if grep -q '<name>maximotogames</name>' "$CFG"; then echo "$CFG: ya tiene Maximoto Games"; LISTOS=$((LISTOS+1)); continue; fi
  [ -f "$CFG.antes-maximoto-games" ] || cp "$CFG" "$CFG.antes-maximoto-games"
  python3 - "$CFG" <<'PY'
import re, sys
p = sys.argv[1]
t = open(p, encoding='utf-8').read()
m = re.search(r'<system>(?:(?!</system>).)*?<name>ports</name>.*?</system>', t, re.S)
if not m:
    sys.exit('no hay bloque ports')
b = m.group(0)
b = re.sub(r'<name>ports</name>', '<name>maximotogames</name>', b)
b = re.sub(r'<fullname>.*?</fullname>', '<fullname>Maximoto Games</fullname>', b, flags=re.S)
b = re.sub(r'<path>.*?</path>', '<path>/roms/maximotogames/</path>', b, flags=re.S)
b = re.sub(r'<extension>.*?</extension>', '<extension>.sh .SH</extension>', b, flags=re.S)
b = re.sub(r'<platform>.*?</platform>', '<platform>pc</platform>', b, flags=re.S)
b = re.sub(r'<theme>.*?</theme>', '<theme>maximotogames</theme>', b, flags=re.S)
i = t.index('<system>')          # primera de la lista: sale al principio del menu
t = t[:i] + b + '\n\t' + t[i:]
open(p, 'w', encoding='utf-8').write(t)
PY
  if [ $? -eq 0 ] && grep -q '<name>maximotogames</name>' "$CFG"; then
    echo "$CFG: Maximoto Games agregada"; CAMBIADOS=$((CAMBIADOS+1))
  else
    echo "$CFG: no se pudo; se regresa el original"; cp "$CFG.antes-maximoto-games" "$CFG"
  fi
done
echo "Agregada en $CAMBIADOS archivos; ya estaba en $LISTOS."

chown -R ark:ark /roms/maximotogames 2>/dev/null
sync

# Comprobar 20 s despues de reiniciar el menu que sigue ahi
setsid bash -c 'sleep 20; L=/roms/maximot-logs/instalar-maximoto-games.txt
  echo "-- 20 s despues de reiniciar el menu:" >> $L
  for C in /etc/emulationstation/es_systems.cfg /etc/emulationstation/es_systems.cfg.sd1; do
    [ -f "$C" ] && echo "$C: maximotogames=$(grep -c "<name>maximotogames</name>" "$C")" >> $L; done
  sync' >/dev/null 2>&1 < /dev/null &

echo "Listo."
echo "Listo. Se reinicia el menu para que aparezca Maximoto Games." > /dev/tty1 2>/dev/null
# Durante la instalacion de MaximotOS (al arrancar) el menu todavia no corre: no se reinicia.
if [ -z "$MAXIMOT_INSTALANDO" ]; then
  sleep 3
  systemctl restart emulationstation
fi
