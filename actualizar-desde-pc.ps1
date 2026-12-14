# MaximotOS - copia a este repositorio solo lo que se publica en GitHub.
# Uso:  powershell -ExecutionPolicy Bypass -File actualizar-desde-pc.ps1 [-Origen C:\ruta\MaximotOS]
# Nunca copia ROMs, BIOS, juegos descargados, imagenes del sistema, respaldos ni datos de la consola.
param([string]$Origen = (Join-Path (Split-Path $PSScriptRoot) 'MaximotOS'))

$ErrorActionPreference = 'Stop'
$R = $PSScriptRoot
if (-not (Test-Path $Origen)) { throw "No encuentro la carpeta MaximotOS en $Origen" }

function Espejo([string]$de, [string]$a, [string[]]$sinCarpetas = @(), [string[]]$sinArchivos = @()) {
    New-Item -ItemType Directory -Force $a | Out-Null
    $xd = @(); foreach ($c in $sinCarpetas) { $xd += '/XD'; $xd += $c }
    $xf = @(); foreach ($c in $sinArchivos) { $xf += '/XF'; $xf += $c }
    robocopy $de $a /MIR /NFL /NDL /NJH /NJS /NP @xd @xf | Out-Null
    if ($LASTEXITCODE -ge 8) { throw "Fallo la copia de $de" }
}

# --- juegos originales (codigo, lanzador, controles, capturas)
$JUEGOS = @{ 'Galaxia Maximot' = 'galaxiamaximot'; 'Karts Maximot' = 'kartsmaximot'; 'Salto Maximot' = 'saltomaximot'; 'Excavabot' = 'excavabot' }
foreach ($n in $JUEGOS.Keys) {
    Espejo (Join-Path $Origen "2-JUEGOS-MAXIMOT\$n") (Join-Path $R "juegos\$n") @() @('*.love', '*.antes-*')
}
Copy-Item (Join-Path $Origen '2-JUEGOS-MAXIMOT\JUGAR *.bat') (Join-Path $R 'juegos') -Force

# --- carpeta de los juegos en la consola (sin el motor LOVE: se baja aparte)
Espejo (Join-Path $Origen '9-MAXIMOTO-GAMES') (Join-Path $R 'consola\maximoto-games') @('.motor-love', 'galaxiamaximot', 'kartsmaximot', 'saltomaximot', 'excavabot')

# --- menu nuevo (EmulationStation con cambios de MaximotOS)
Espejo (Join-Path $Origen '12-MENU-FUENTE\maximotos') (Join-Path $R 'menu\maximotos') @('resources-original-arkos4clone', 'build', '.git')
Copy-Item (Join-Path $Origen '12-MENU-FUENTE\*.sh') (Join-Path $R 'menu') -Force

# --- tema del menu y logo
Espejo (Join-Path $Origen '8-TEMA-MENU\maximotos') (Join-Path $R 'tema\maximotos')
Espejo (Join-Path $Origen '8-TEMA-MENU\bateria') (Join-Path $R 'tema\bateria')
Copy-Item (Join-Path $Origen '8-TEMA-MENU\generar-tema.py') (Join-Path $R 'tema') -Force
New-Item -ItemType Directory -Force (Join-Path $R 'logo') | Out-Null
Copy-Item (Join-Path $Origen '7-LOGO-ARRANQUE\logo-maximotOS.png') (Join-Path $R 'logo') -Force

# --- MaxiCarga: solo el codigo fuente (el .exe va en Releases, no en el repositorio)
Espejo (Join-Path $Origen '10-MAXICARGA\fuente') (Join-Path $R 'maxicarga\fuente') @() @('informe-consola.txt', '*.exe')

Write-Host "Listo. Revisa con: git status"
