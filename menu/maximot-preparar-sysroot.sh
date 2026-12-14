#!/bin/bash
# MaximotOS - arma un compilador AISLADO en /home/ark/maximot-build/sysroot.
# Regla: NADA se escribe fuera de /home/ark/maximot-build (nunca extraer paquetes sobre /).
set -u
B=/home/ark/maximot-build
S=$B/sysroot
O=/roms/maximot-data/menu-build
case "$S" in /home/ark/maximot-build/sysroot) ;; *) echo "ruta de sysroot inesperada"; exit 1;; esac
rm -rf -- "$S"; mkdir -p "$S"
for d in "$O"/deb/*.deb "$O"/toolchain/*.deb; do
  dpkg-deb -x "$d" "$S" || { echo "ERROR extrayendo $d"; exit 1; }
done
# cabeceras GLES 1 (Renderer_GLES10): las del paquete libmali-rk-dev que trae el codigo original
[ -d "$O/gles1/GLES" ] && cp -r "$O/gles1/GLES" "$S/usr/include/"
# dentro del sysroot, /lib es enlace a usr/lib (igual que el sistema)
rm -rf -- "$S/lib"; ln -s usr/lib "$S/lib"
L=$S/usr/lib/aarch64-linux-gnu
mkdir -p "$L"
# enlaces .so de los -dev que apuntan a librerias que solo tiene el sistema
for l in "$L"/*.so "$L"/*.so.*; do
  [ -L "$l" ] || continue
  t=$(readlink "$l"); [ -e "$L/$t" ] || [ -e "$t" ] || ln -sf "/usr/lib/aarch64-linux-gnu/$(basename "$t")" "$l"
done
# librerias del sistema que el sysroot no trae (libc, SDL2, Mali, curl...): enlaces
for f in /usr/lib/aarch64-linux-gnu/*.so* /usr/lib/aarch64-linux-gnu/*.o; do
  n=$(basename "$f"); [ -e "$L/$n" ] || [ -L "$L/$n" ] || ln -s "$f" "$L/$n"
done
# enlazar contra lo MISMO que usa el menu original: SDL2 del sistema y graficos Mali (/usr/local/lib)
ln -sfn /usr/lib/aarch64-linux-gnu/libSDL2-2.0.so.0 "$L/libSDL2.so"
for g in libEGL.so libGLESv2.so libGLESv1_CM.so; do
  [ -e "/usr/local/lib/aarch64-linux-gnu/$g" ] && ln -sfn "/usr/local/lib/aarch64-linux-gnu/$g" "$L/$g"
done
[ -e "$S/usr/lib/ld-linux-aarch64.so.1" ] || ln -s /usr/lib/aarch64-linux-gnu/ld-linux-aarch64.so.1 "$S/usr/lib/ld-linux-aarch64.so.1"
[ -e "$L/libMali.so" ] || ls /usr/lib/aarch64-linux-gnu/libMali.so 2>/dev/null
for pc in $(find "$S" -name '*.pc'); do sed -i "s#^prefix=/usr\$#prefix=$S/usr#" "$pc"; done
# la consola no usa X11: egl/glesv2 del sysroot sin dependencias de X11 (se compila con EGL_NO_X11)
for pc in "$L"/pkgconfig/egl.pc "$L"/pkgconfig/glesv2.pc "$S"/usr/share/pkgconfig/egl.pc "$S"/usr/share/pkgconfig/glesv2.pc; do
  [ -f "$pc" ] && sed -i -E 's/^(Requires(\.private)?:).*/\1/' "$pc"
done

# entorno para usar el compilador del sysroot
cat > "$B/entorno.sh" <<EOF
export S=$S
export LD_LIBRARY_PATH=$L
export PATH=$S/usr/bin:\$PATH
export PKG_CONFIG_SYSROOT_DIR=
export PKG_CONFIG_LIBDIR=$L/pkgconfig:$S/usr/share/pkgconfig:$S/usr/lib/pkgconfig
export CC="$S/usr/bin/aarch64-linux-gnu-gcc-9 --sysroot=$S -B$S/usr/bin/"
export CXX="$S/usr/bin/aarch64-linux-gnu-g++-9 --sysroot=$S -B$S/usr/bin/"
EOF
. "$B/entorno.sh"
echo "--- herramientas"
$CXX --version | head -n1
"$S/usr/bin/cmake" --version | head -n1 || ldd "$S/usr/bin/cmake" | grep 'not found'
for m in sdl2 SDL2_mixer libcurl freetype2 RapidJSON egl glesv2 libvlc alsa; do printf '%-12s %s\n' $m "$(pkg-config --modversion $m 2>&1 | head -n1)"; done
echo "--- prueba de compilar y enlazar"
cat > "$B/prueba.cpp" <<'EOF'
#include <vector>
#include <string>
#include <SDL2/SDL.h>
#include <curl/curl.h>
#include <FreeImage.h>
#include <GLES2/gl2.h>
#include <EGL/egl.h>
int main(){ std::vector<std::string> v{"ok"}; SDL_GetTicks(); curl_version(); FreeImage_GetVersion(); return v.size()-1; }
EOF
$CXX -O2 "$B/prueba.cpp" -o "$B/prueba" $(pkg-config --cflags --libs sdl2 libcurl) -lfreeimage -lGLESv2 -lEGL && "$B/prueba" && echo "COMPILADOR AISLADO OK"
rm -f "$B/prueba" "$B/prueba.cpp"
du -sh "$S"; df -h / | tail -n1
