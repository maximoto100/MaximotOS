# Compila MaxiCarga.exe (no necesita Visual Studio: usa el compilador del SDK de .NET contra .NET Framework 4.8 de Windows)
$ErrorActionPreference = 'Stop'
$f   = Split-Path -Parent $MyInvocation.MyCommand.Path
$out = if ($args[0]) { $args[0] } else { Join-Path (Split-Path -Parent $f) 'MaxiCarga.exe' }   # opcional: otra salida, para probar sin cerrar el que está abierto
$fw  = 'C:\Windows\Microsoft.NET\Framework64\v4.0.30319'
$csc = Get-ChildItem 'C:\Program Files\dotnet\sdk\*\Roslyn\bincore\csc.dll' | Sort-Object FullName | Select-Object -Last 1

# icono (PNG de 256 dentro de un .ico) a partir del logo
$ico = Join-Path $f 'icono.ico'
if (-not (Test-Path $ico)) {
  Add-Type -AssemblyName System.Drawing
  # $src = [Drawing.Image]::FromFile('...\7-LOGO-ARRANQUE\logo-maximotOS.png')   (antes con la ruta completa de la PC)
  $src = [Drawing.Image]::FromFile((Join-Path (Split-Path (Split-Path $PSScriptRoot)) '7-LOGO-ARRANQUE\logo-maximotOS.png'))
  $b = New-Object Drawing.Bitmap 256,256; $g = [Drawing.Graphics]::FromImage($b)
  $g.InterpolationMode = 'HighQualityBicubic'
  # recorta la consolita (parte de arriba del logo)
  $g.DrawImage($src, (New-Object Drawing.Rectangle 0,0,256,256), (New-Object Drawing.Rectangle 180,80,360,360), [Drawing.GraphicsUnit]::Pixel)
  $ms = New-Object IO.MemoryStream; $b.Save($ms, [Drawing.Imaging.ImageFormat]::Png); $png = $ms.ToArray()
  $g.Dispose(); $b.Dispose(); $src.Dispose()
  $w = New-Object IO.BinaryWriter([IO.File]::Create($ico))
  $w.Write([uint16]0); $w.Write([uint16]1); $w.Write([uint16]1)
  $w.Write([byte]0); $w.Write([byte]0); $w.Write([byte]0); $w.Write([byte]0)
  $w.Write([uint16]1); $w.Write([uint16]32); $w.Write([uint32]$png.Length); $w.Write([uint32]22)
  $w.Write($png); $w.Close()
}

$refs = 'mscorlib.dll','System.dll','System.Core.dll','System.Xml.dll','System.Xaml.dll','WPF\WindowsBase.dll','System.IO.Compression.dll','System.IO.Compression.FileSystem.dll','System.Web.Extensions.dll','System.Management.dll','System.Windows.Forms.dll','WPF\PresentationCore.dll','WPF\PresentationFramework.dll','System.Security.dll' |
  ForEach-Object { "-r:$fw\$_" }
& dotnet $csc.FullName -nologo -noconfig -nostdlib -target:winexe -langversion:latest -nullable:enable -optimize+ -platform:anycpu `
  $refs "-win32icon:$ico" "-resource:$f\Ventana.xaml,MaxiCarga.Ventana.xaml" "-resource:$ico,MaxiCarga.icono.ico" "-resource:$(Split-Path -Parent $f)\dispositivos.json,MaxiCarga.dispositivos.json" `
  "-out:$out" "$f\Programa.cs" "$f\Sistemas.cs" "$f\Respaldo.cs" "$f\Asistente.cs" "$f\Portadas.cs" "$f\Fotos.cs" "$f\Salud.cs" "$f\Actualizar.cs"
if ($LASTEXITCODE -ne 0) { throw "No compiló" }
"Listo: $out  ($([math]::Round((Get-Item $out).Length/1KB)) KB)"

# "Compartir internet con mi consola.exe": va junto a MaxiCarga y en la unidad MAXIMOTOS de la consola
$ci = Join-Path (Split-Path -Parent $out) 'Compartir internet con mi consola.exe'
$refs2 = 'mscorlib.dll','System.dll','System.Core.dll','System.Drawing.dll','System.Windows.Forms.dll','System.Management.dll','Microsoft.CSharp.dll' | ForEach-Object { "-r:$fw\$_" }
& dotnet $csc.FullName -nologo -noconfig -nostdlib -target:winexe -langversion:latest -nullable:enable -optimize+ -platform:anycpu $refs2 "-win32icon:$ico" "-out:$ci" "$f\CompartirInternet.cs"
if ($LASTEXITCODE -ne 0) { throw "No compiló Compartir internet" }
$tm = Join-Path (Split-Path -Parent $f) 'tareas\modo-pc'
if (Test-Path $tm) { Copy-Item $ci $tm -Force }
"Listo: $ci"
