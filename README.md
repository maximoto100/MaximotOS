# MaximotOS

Sistema y juegos para consola portátil, hechos por **Maximoto100**.

MaximotOS personaliza una consola portátil con Linux (basada en ArkOS) para que sea fácil de usar, no se caliente y traiga juegos originales.

## Juegos originales

Hechos desde cero en [LÖVE 11.5](https://love2d.org):

| Juego | De qué trata |
|---|---|
| **Galaxia Infinita** | Naves: aliens, jefes, cofres con armas y 12 naves para elegir |
| **Turbo Karts** | Carreras en 3D: copas, viajes, Gran Viaje de 12 pistas, modo explorar y obstáculos |
| **Saltabot** | Plataformas: 5 mundos, salas secretas, tesoros, power-ups, niveles RETO y personajes con habilidades |
| **Excavabot** | Un robot minero cava hasta el corazón de la Tierra: minerales, reliquias, mejoras y 5 zonas |

### Jugar en la PC
1. Instala LÖVE 11.5 desde [love2d.org](https://love2d.org).
2. Arrastra la carpeta `gamedata` de un juego (por ejemplo `juegos/Excavabot/excavabot/gamedata`) sobre `love.exe`.

### Jugar en la consola
Copia la carpeta del juego y su archivo `.sh` a `/roms/maximotogames/` (ver `consola/maximoto-games`).
Se necesita PortMaster con el motor LÖVE 11.5.

## Carpetas

| Carpeta | Qué tiene |
|---|---|
| `juegos/` | El código de los 4 juegos |
| `consola/maximoto-games/` | Lista del menú, portadas y lanzadores para la consola |
| `menu/` | Menú nuevo de MaximotOS: una versión modificada de EmulationStation (licencia MIT, ver `menu/maximotos/LICENSE.md`) y los scripts para compilarlo en la consola |
| `tema/` | Tema del menú y el generador del tema |
| `logo/` | Logo de MaximotOS |
| `maxicarga/fuente/` | Código de MaxiCarga, el programa de Windows que instala y actualiza MaximotOS |

## Lo que NO viene aquí

Este repositorio **no trae ROMs, BIOS ni juegos de otras personas**, y nunca los va a traer.
Los programas ya compilados (como `MaxiCarga.exe`) se publican en *Releases*.

## Créditos

- Menú basado en EmulationStation (Alec Lofquist y colaboradores, licencia MIT) y en el trabajo de la comunidad de ArkOS.
- Letra del tema: Cabin, por Impallari Type (SIL Open Font License 1.1).
- Motor de los juegos: LÖVE (licencia zlib).
