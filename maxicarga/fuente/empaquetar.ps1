# Arma la carpeta "paquete" que MaxiCarga instala en cada consola (MaximotOS sin juegos).
$ErrorActionPreference = 'Stop'
# $b = '...\MaximotOS'   (antes con la ruta completa de la PC)
$b = Split-Path (Split-Path $PSScriptRoot)
$p = Join-Path $b '10-MAXICARGA\paquete'
$e = Join-Path $p 'EASYROMS'
New-Item -ItemType Directory -Force "$e\tools", "$e\maximot-data" | Out-Null
robocopy "$b\8-TEMA-MENU\maximotos" "$e\themes\maximotos" /MIR /NJH /NJS /NDL /NFL /NP | Out-Null
robocopy "$b\9-MAXIMOTO-GAMES\maximotogames" "$e\maximotogames" /MIR /NJH /NJS /NDL /NFL /NP | Out-Null
robocopy "$b\7-LOGO-ARRANQUE\launchimages" "$e\launchimages" /E /NJH /NJS /NDL /NFL /NP | Out-Null
robocopy "$b\7-LOGO-ARRANQUE\pantallas-carga\maximotos" "$e\maximot-data\carga" /MIR /NJH /NJS /NDL /NFL /NP | Out-Null
Get-ChildItem "$e\tools" -Filter *.sh | Remove-Item
foreach ($d in "$b\5-PROTECCION-MAXIMOT", "$b\9-MAXIMOTO-GAMES\tools", "$b\7-LOGO-ARRANQUE\pantallas-carga", "$b\11-RED") {
    Get-ChildItem $d -Filter 'MaximotOS - *.sh' | Copy-Item -Destination "$e\tools" -Force
}
[IO.File]::WriteAllText("$e\maximot-data\version.txt", "0.1 (" + (Get-Date -Format 'yyyy-MM-dd') + ")")
Copy-Item "$b\12-INSTALADOR\instalar-maximotos.sh" $p -Force
Copy-Item "$b\7-LOGO-ARRANQUE\logo-maximotOS.png" $p -Force
$n = (Get-ChildItem $p -Recurse -File).Count; $t = (Get-ChildItem $p -Recurse -File | Measure-Object Length -Sum).Sum
"Paquete listo: $n archivos, {0:N1} MB" -f ($t / 1MB)