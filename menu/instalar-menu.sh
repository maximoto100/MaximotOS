#!/bin/bash
# MaximotOS - instala el menu compilado (EmulationStation MaximotOS) con regreso automatico.
# Respaldos (no se borra nada):
#   /usr/bin/emulationstation/emulationstation.arkos4clone   programa original
#   /usr/bin/emulationstation/resources-arkos4clone/         iconos originales
#   /roms/themes/maximotos/main.xml.antes-menu               tema anterior
ESD=/usr/bin/emulationstation
NUEVO=/home/ark/maximot-build/salida/emulationstation
SRC=/home/ark/maximot-build/src/resources
TEMA=/roms/themes/maximotos/main.xml
LOG=/roms/maximot-logs/menu-instalar.log
exec > >(tee -a "$LOG") 2>&1
echo "=== $(date) instalar menu MaximotOS"

[ -x "$NUEVO" ] || { echo "ERROR: no hay programa compilado en $NUEVO"; exit 1; }
file "$NUEVO" | grep -q aarch64 || { echo "ERROR: el programa no es aarch64"; exit 1; }
ldd "$NUEVO" | grep -q 'not found' && { echo "ERROR: faltan librerias:"; ldd "$NUEVO" | grep 'not found'; exit 1; }

# --- respaldos (solo la primera vez, para conservar el original de fabrica)
[ -f "$ESD/emulationstation.arkos4clone" ] || cp -a "$ESD/emulationstation" "$ESD/emulationstation.arkos4clone"
if [ ! -d "$ESD/resources-arkos4clone" ]; then
  mkdir -p "$ESD/resources-arkos4clone/battery"
  for f in network.svg network_active.svg network_off.svg splash.svg bluetooth.svg bluetooth_off.svg bluetooth_active.svg; do
    [ -f "$ESD/resources/$f.antes-maximotos" ] && cp -a "$ESD/resources/$f.antes-maximotos" "$ESD/resources-arkos4clone/$f" || cp -a "$ESD/resources/$f" "$ESD/resources-arkos4clone/$f" 2>/dev/null
  done
  for f in "$ESD"/resources/battery/*.svg; do
    n=$(basename "$f"); [ -f "$f.antes-maximotos" ] && cp -a "$f.antes-maximotos" "$ESD/resources-arkos4clone/battery/$n" || cp -a "$f" "$ESD/resources-arkos4clone/battery/$n"
  done
fi
cp -a "$TEMA" "$TEMA.antes-menu"

regresar() {
  echo "!!! el menu nuevo no arranco: regreso al original"
  systemctl stop emulationstation
  cp -a "$ESD/emulationstation.arkos4clone" "$ESD/emulationstation"
  cp -a "$TEMA.antes-menu" "$TEMA"
  systemctl start emulationstation
  echo "regresado al menu original"
  exit 3
}

# --- instalar
systemctl stop emulationstation
sleep 1
install -m 755 "$NUEVO" "$ESD/emulationstation"
cp "$SRC"/battery/*.svg "$ESD/resources/battery/"
for f in network.svg network_active.svg network_off.svg splash.svg; do cp "$SRC/$f" "$ESD/resources/$f"; done
cp main.xml "$TEMA"

# --- el menu ya lee la red y el Bluetooth por si mismo: se apagan los servicios que lo hacian
systemctl disable --now es-status-daemon 2>/dev/null
rm -f /tmp/es-wifi-state /tmp/es-bt-state
if systemctl is-enabled maximot-icono-red >/dev/null 2>&1; then
  systemctl disable --now maximot-icono-red
  ip link del maxired0 2>/dev/null
fi

systemctl start emulationstation
echo "esperando 40 s a que arranque..."
sleep 40
PID=$(pgrep -x emulationstation | head -n1)
if [ -z "$PID" ] || ! systemctl is-active emulationstation >/dev/null; then regresar; fi
grep -iE 'error|fatal' /home/ark/.emulationstation/es_log.txt 2>/dev/null | tail -n 5
echo "OK: menu MaximotOS corriendo (pid $PID)"
ps -o pid,pcpu,rss,cmd -p "$PID"
