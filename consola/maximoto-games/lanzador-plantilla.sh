#!/bin/bash
# Lanzador de un juego de Maximoto Games (LOVE 11.5)
# Para un juego nuevo: copia este archivo como "Nombre del Juego.sh" y cambia
# solo la linea JUEGO= por el nombre de la carpeta del juego.
JUEGO=CARPETA_DEL_JUEGO

XDG_DATA_HOME=${XDG_DATA_HOME:-$HOME/.local/share}
for c in /opt/system/Tools/PortMaster /opt/tools/PortMaster "$XDG_DATA_HOME/PortMaster" /roms/ports/PortMaster; do
  [ -f "$c/control.txt" ] && controlfolder="$c" && break
done

GAMEDIR="/roms/maximotogames/$JUEGO"
CONFDIR="$GAMEDIR/conf/"
mkdir -p "$CONFDIR"
cd "$GAMEDIR" || exit 1
> "$GAMEDIR/log.txt" && exec > >(tee "$GAMEDIR/log.txt") 2>&1
export XDG_DATA_HOME="$CONFDIR"

# Motor LOVE 11.5: el de PortMaster; si no lo trae, la copia de MaximotOS (/roms/maximotogames/.motor-love)
MOTOR=/roms/maximotogames/.motor-love
if [ -n "$controlfolder" ] && { [ -f "$controlfolder/runtimes/love_11.5/love.txt" ] || [ -f "$MOTOR/love.aarch64" ]; }; then
  source "$controlfolder/control.txt"
  [ -f "${controlfolder}/mod_${CFW_NAME}.txt" ] && source "${controlfolder}/mod_${CFW_NAME}.txt"
  get_controls
  export SDL_GAMECONTROLLERCONFIG="$sdl_controllerconfig"
  if [ -f "$controlfolder/runtimes/love_11.5/love.txt" ]; then
    source "$controlfolder/runtimes/love_11.5/love.txt"
  else
    echo "Usando el motor LOVE de MaximotOS"
    # la memoria (exFAT) no guarda permisos: se copia a /tmp para poder ejecutarlo
    R=/tmp/maximot-love; [ -x "$R/love.aarch64" ] || { mkdir -p "$R" && cp -r "$MOTOR"/. "$R"/ && chmod +x "$R/love.aarch64"; }
    export LOVE_GPTK="love.aarch64" LOVE_BINARY="$R/love.aarch64"
    export LOVE_RUN="env LD_LIBRARY_PATH=$R/libs.aarch64:$LD_LIBRARY_PATH $R/love.aarch64"
  fi
  $GPTOKEYB "$LOVE_GPTK" -c "./$JUEGO.gptk" &
  pm_platform_helper "$LOVE_BINARY"
  $LOVE_RUN gamedata
  pm_finish
else
  echo "Falta PortMaster con LOVE 11.5"
  printf "\033c\n\n  Para jugar falta instalar PortMaster:\n  Opciones -> Tools -> Install.PortMaster\n" > /dev/tty1
  sleep 8
fi
