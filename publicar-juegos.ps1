# MaximotOS - publica en GitHub de un solo paso:
#   1. copia lo nuevo desde la carpeta MaximotOS (actualizar-desde-pc.ps1)
#   2. revisa que no se cuele nada privado
#   3. sube el codigo (git push)
#   4. arma un .love (PC) y un .zip (consola) por juego y crea el Release
# Uso:  powershell -ExecutionPolicy Bypass -File publicar-juegos.ps1 [-Version 1.1] [-Notas "que cambio"]
param([string]$Version = '', [string]$Notas = '', [string]$Origen = (Join-Path (Split-Path $PSScriptRoot) 'MaximotOS'))

$ErrorActionPreference = 'Stop'
$R = $PSScriptRoot
Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem

# --- 1. copiar lo nuevo
& (Join-Path $R 'actualizar-desde-pc.ps1') -Origen $Origen

# --- 2. revision de datos privados (si encuentra algo, no publica nada)
$malo = Get-ChildItem $R -Recurse -File | Where-Object { $_.FullName -notmatch '\\\.git\\' -and $_.Extension -notin '.png', '.ttf', '.jpg', '.gif', '.ico', '.svg' } |
    Select-String -Pattern 'C:\\Users\\', 'ghp_[A-Za-z0-9]{20}', 'github_pat_', 'BEGIN (RSA|OPENSSH) PRIVATE' |
    Where-Object { $_.Path -notmatch 'publicar-juegos\.ps1$' }
if ($malo) { $malo | ForEach-Object { Write-Host "PRIVADO? $($_.Path):$($_.LineNumber)" }; throw 'Se encontro algo privado. No se publico nada.' }
$raros = Get-ChildItem $R -Recurse -File | Where-Object { $_.FullName -notmatch '\\\.git\\' -and $_.Length -gt 10MB }
if ($raros) { throw "Archivo muy grande, revisalo: $($raros[0].FullName)" }

# --- 3. subir el codigo
Push-Location $R
try {
    git add -A
    $cambios = git diff --cached --name-only
    if ($cambios) {
        $msg = if ($Notas) { $Notas } else { 'Actualizacion de MaximotOS' }
        git commit -q -m $msg -m 'Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>'
        Write-Host "Codigo: $(@($cambios).Count) archivos cambiados"
    } else { Write-Host 'Codigo: sin cambios' }
    git push -q origin main
} finally { Pop-Location }

# --- 4. descargas por juego
$JUEGOS = @(
    @{n = 'Excavabot';        dir = 'Excavabot';       id = 'excavabot';      sh = 'Excavabot.sh';       txt = 'un robot minero cava hasta el corazon de la Tierra' },
    @{n = 'Saltabot';         dir = 'Salto Maximot';   id = 'saltomaximot';   sh = 'Salto Maximot.sh';   txt = 'plataformas con 5 mundos, salas secretas y jefes' },
    @{n = 'Turbo-Karts';      dir = 'Karts Maximot';   id = 'kartsmaximot';   sh = 'Karts Maximot.sh';   txt = 'carreras en 3D con copas y el Gran Viaje' },
    @{n = 'Galaxia-Infinita'; dir = 'Galaxia Maximot'; id = 'galaxiamaximot'; sh = 'Galaxia Maximot.sh'; txt = 'naves, aliens, jefes y cofres con armas' }
)
$J = Join-Path $Origen '2-JUEGOS-MAXIMOT'
$C = Join-Path $Origen '9-MAXIMOTO-GAMES\maximotogames'
$out = Join-Path (Split-Path $R) 'MaximotOS-Releases'
New-Item -ItemType Directory -Force $out | Out-Null
Get-ChildItem $out -File -Include *.love, *.zip -Recurse | Remove-Item

function Zip-Crear([string]$destino, [array]$entradas) {
    $z = [IO.Compression.ZipFile]::Open($destino, 'Create')
    foreach ($e in $entradas) { [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($z, $e[0], $e[1].Replace('\', '/'), 'Optimal') }
    $z.Dispose()
}
$archivos = @()
foreach ($g in $JUEGOS) {
    $gd = Join-Path $J "$($g.dir)\$($g.id)\gamedata"
    $pc = Join-Path $out "$($g.n)-PC.love"
    Zip-Crear $pc @(@("$gd\main.lua", 'main.lua'), @("$gd\conf.lua", 'conf.lua'))
    $co = Join-Path $out "$($g.n)-consola.zip"
    Zip-Crear $co @(
        @("$gd\main.lua", "$($g.id)\gamedata\main.lua"), @("$gd\conf.lua", "$($g.id)\gamedata\conf.lua"),
        @((Join-Path $J "$($g.dir)\$($g.id)\$($g.id).gptk"), "$($g.id)\$($g.id).gptk"),
        @((Join-Path $C $g.sh), $g.sh), @((Join-Path $C "images\$($g.id).png"), "images\$($g.id).png"))
    $archivos += $pc, $co
}

# --- version: la que digas, o la siguiente despues de la ultima publicada
if (-not $Version) {
    $ult = gh release list -R maximoto100/MaximotOS --limit 50 --json tagName --jq '.[].tagName' 2>$null | Where-Object { $_ -match '^juegos-v(\d+)\.(\d+)$' } | Select-Object -First 1
    if ($ult -match '^juegos-v(\d+)\.(\d+)$') { $Version = "$($Matches[1]).$([int]$Matches[2] + 1)" } else { $Version = '1.0' }
}
$tag = "juegos-v$Version"

$tabla = ($JUEGOS | ForEach-Object { "| **$($_.n.Replace('-', ' '))**: $($_.txt) | ``$($_.n)-PC.love`` | ``$($_.n)-consola.zip`` |" }) -join "`n"
$cuerpo = @"
## Juegos de Maximoto100 - version $Version

$(if ($Notas) { "**Novedades:** $Notas`n" })
| Juego | Para PC | Para la consola |
|---|---|---|
$tabla

### Jugar en la PC
1. Instala LOVE 11.5 (gratis) desde https://love2d.org
2. Haz doble clic en el archivo ``.love`` del juego.

### Jugar en la consola
1. Descomprime el ``.zip`` del juego.
2. Copia todo lo que trae a ``/roms/maximotogames/`` en la memoria de la consola.
3. Se necesita PortMaster con el motor LOVE 11.5.

Estos archivos no traen ROMs, BIOS ni juegos de otras personas.
"@
$notasArchivo = Join-Path $out 'notas.md'
[IO.File]::WriteAllText($notasArchivo, $cuerpo, (New-Object Text.UTF8Encoding $false))

gh release create $tag @archivos -R maximoto100/MaximotOS --title "Juegos de Maximoto100 - v$Version" --notes-file $notasArchivo --target main
Write-Host "Publicado: https://github.com/maximoto100/MaximotOS/releases/tag/$tag"
