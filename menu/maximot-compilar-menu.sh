#!/bin/bash
# MaximotOS - compila el menu (EmulationStation MaximotOS) dentro de la consola
# con el compilador AISLADO de /home/ark/maximot-build/sysroot (maximot-preparar-sysroot.sh).
# No instala nada en el sistema; el resultado queda en /home/ark/maximot-build/salida.
# Cuidado de la consola:
#   - prioridad baja (nice 19) y solo 2 nucleos
#   - se PAUSA a 70 C y sigue al bajar a 60 C (el guardian maximot-registro sigue activo)
#   - se PAUSA con pila <= 25 % sin cargador y sigue al conectarlo o subir de 35 %
ORIGEN=/roms/maximot-data/menu-build
B=/home/ark/maximot-build
LOG=/roms/maximot-logs/menu-build.log
ESTADO=$ORIGEN/estado.txt
mkdir -p /roms/maximot-logs
exec >>"$LOG" 2>&1
estado(){ echo "$(date '+%H:%M:%S') $*" | tee "$ESTADO"; }

estado "inicio"
[ -f "$B/entorno.sh" ] || { estado "ERROR falta el compilador aislado (sysroot)"; exit 1; }
. "$B/entorno.sh"
if [ "${1:-}" = seguir ] && [ -f "$B/build/Makefile" ]; then   # seguir donde se quedo (no recompila lo hecho)
  cd "$B/build"
else
rm -rf "$B/src" "$B/build"
mkdir -p "$B/src" "$B/build" "$B/salida"
cp -r "$ORIGEN/src/." "$B/src/" || { estado "ERROR copiando codigo"; exit 1; }
fi
# cmake se vuelve a correr siempre: en una carpeta ya configurada es rapido y no recompila lo hecho
estado "configurando"
cd "$B/build"
DEF="-O2 -DEGL_NO_X11 -DMESA_EGL_NO_X11_HEADERS -I$S/usr/include/freetype2 -I$S/usr/include/SDL2 -I$S/usr/include/libpng16"
nice -n 19 "$S/usr/bin/cmake" "$B/src" -DCMAKE_BUILD_TYPE=Release -DGLES=ON \
   -DCMAKE_C_COMPILER="$S/usr/bin/aarch64-linux-gnu-gcc-9" -DCMAKE_CXX_COMPILER="$S/usr/bin/aarch64-linux-gnu-g++-9" \
   -DCMAKE_SYSROOT="$S" -DCMAKE_FIND_ROOT_PATH="$S" \
   -DCMAKE_C_FLAGS="$DEF -B$S/usr/bin/" -DCMAKE_CXX_FLAGS="$DEF -B$S/usr/bin/" \
   -DCMAKE_EXE_LINKER_FLAGS="-B$S/usr/bin/ -Wl,-rpath-link,$S/usr/lib/aarch64-linux-gnu -Wl,-rpath-link,/usr/local/lib/aarch64-linux-gnu -Wl,-rpath-link,/usr/lib/aarch64-linux-gnu -Wl,-rpath-link,/usr/lib/aarch64-linux-gnu/pulseaudio -Wl,--allow-shlib-undefined" \
   -DCMAKE_CXX_STANDARD_LIBRARIES="-ldl -lpthread" \
   -DFREEIMAGE_HOME="$S/usr" || { estado "ERROR en cmake"; exit 1; }

# --- compilar con vigilancia de temperatura y pila
estado "compilando"
setsid nice -n 19 make -j2 &
MK=$!
PAUSADO=0
while kill -0 $MK 2>/dev/null; do
  t=$(( $(cat /sys/class/thermal/thermal_zone0/temp 2>/dev/null || echo 0) / 1000 ))
  p=$(cat /sys/class/power_supply/battery/capacity 2>/dev/null || echo 100)
  c=$(cat /sys/class/power_supply/ac/online 2>/dev/null || echo 0)
  if [ $PAUSADO = 0 ] && { [ "$t" -ge 70 ] || { [ "$p" -le 25 ] && [ "$c" != 1 ]; }; }; then
    kill -STOP -- -$MK 2>/dev/null; PAUSADO=1; estado "pausado temp=${t}C pila=${p}% cargador=$c"
  elif [ $PAUSADO = 1 ] && [ "$t" -le 60 ] && { [ "$p" -ge 35 ] || [ "$c" = 1 ]; }; then
    kill -CONT -- -$MK 2>/dev/null; PAUSADO=0; estado "compilando temp=${t}C pila=${p}%"
  fi
  [ $PAUSADO = 0 ] && echo "$(date '+%H:%M:%S') compilando temp=${t}C pila=${p}% cargador=$c" > "$ESTADO"
  sleep 15
done
wait $MK; R=$?
[ $R = 0 ] || { estado "ERROR compilando (codigo $R)"; exit 1; }

BIN=$(find "$B/src" "$B/build" -maxdepth 1 -type f -name emulationstation -perm -u+x | head -n1)
[ -n "$BIN" ] || { estado "ERROR no encontre el programa compilado"; exit 1; }
cp "$BIN" "$B/salida/emulationstation"
"$S/usr/bin/strip" "$B/salida/emulationstation" 2>/dev/null
ls -la "$B/salida/emulationstation"
ldd "$B/salida/emulationstation" | grep -E 'not found|Mali|GLES|EGL'
estado "LISTO $(stat -c %s "$B/salida/emulationstation") bytes"
