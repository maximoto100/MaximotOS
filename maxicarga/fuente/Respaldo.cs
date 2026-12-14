// MaxiCarga - Respaldar todo / Restaurar o cargar sistema.
// Regla: primero se respalda, siempre. Respaldar SOLO LEE la memoria.
// Restaurar BORRA la memoria de destino: pide escribir BORRAR y vuelve a revisar que sea una memoria extraíble.
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Runtime.InteropServices;
using System.Threading;
using System.Threading.Tasks;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Threading;

namespace MaxiCarga
{
    // ---------------------------------------------------------------- discos
    static class Discos
    {
        public class Disco
        {
            public int Numero; public long Tamano; public string Nombre = ""; public int Bus; public bool DelSistema; public string Estilo = "";
            public List<char> Letras = new List<char>();
            public string Etiqueta
            {
                get
                {
                    var et = Letras.Select(l => { try { var d = new DriveInfo(l + ":\\"); return l + ": " + (d.IsReady ? d.VolumeLabel : ""); } catch { return l + ":"; } });
                    return $"Disco {Numero} · {Nombre} · {Util.Tam(Tamano)}" + (Letras.Count > 0 ? "  [" + string.Join(", ", et) + "]" : "  [sin unidades que Windows lea]");
                }
            }
            public override string ToString() => Etiqueta;
        }

        static System.Management.ManagementObjectCollection Q(string wql) =>
            new System.Management.ManagementObjectSearcher(new System.Management.ManagementScope(@"\\.\root\Microsoft\Windows\Storage"), new System.Management.ObjectQuery(wql)).Get();

        static char Letra(object? o) { try { char c = Convert.ToChar(o); return char.IsLetter(c) ? c : '\0'; } catch { return '\0'; } }

        // Solo memorias USB / SD / MMC que no sean el disco de Windows.
        public static List<Disco> Extraibles()
        {
            var l = new List<Disco>();
            foreach (System.Management.ManagementObject m in Q("SELECT Number, Size, FriendlyName, BusType, IsSystem, IsBoot, PartitionStyle FROM MSFT_Disk"))
            {
                var d = new Disco
                {
                    Numero = Convert.ToInt32(m["Number"]), Tamano = Convert.ToInt64(m["Size"] ?? 0L), Nombre = m["FriendlyName"]?.ToString() ?? "",
                    Bus = Convert.ToInt32(m["BusType"] ?? 0), DelSistema = (m["IsSystem"] as bool? ?? false) || (m["IsBoot"] as bool? ?? false),
                    Estilo = Convert.ToInt32(m["PartitionStyle"] ?? 0) == 2 ? "GPT" : "MBR",
                };
                if (d.DelSistema || !(d.Bus == 7 || d.Bus == 12 || d.Bus == 13) || d.Tamano <= 0) continue;
                l.Add(d);
            }
            foreach (System.Management.ManagementObject p in Q("SELECT DiskNumber, DriveLetter FROM MSFT_Partition"))
            {
                char c = Letra(p["DriveLetter"]);
                if (c == '\0') continue;
                l.FirstOrDefault(x => x.Numero == Convert.ToInt32(p["DiskNumber"]))?.Letras.Add(c);
            }
            return l.OrderBy(x => x.Numero).ToList();
        }

        // Disco y posición de la partición de una letra (ej. F → disco 2, empieza en el byte X).
        public static (int disco, long inicio, long tamano)? ParticionDe(char letra)
        {
            foreach (System.Management.ManagementObject p in Q("SELECT DiskNumber, DriveLetter, Offset, Size FROM MSFT_Partition"))
                if (char.ToUpperInvariant(Letra(p["DriveLetter"])) == char.ToUpperInvariant(letra))
                    return (Convert.ToInt32(p["DiskNumber"]), Convert.ToInt64(p["Offset"]), Convert.ToInt64(p["Size"]));
            return null;
        }
    }

    // ---------------------------------------------------------------- copia de carpetas (juegos)
    static class Copiador
    {
        static readonly string[] fuera = { "System Volume Information", "$RECYCLE.BIN" };

        public class Resultado { public int Copiados, Iguales, Errores; public long Bytes; public List<string> Fallas = new List<string>(); }

        // Copia todo lo de origen a destino. No borra nada; lo que ya está igual (mismo tamaño) se deja.
        public static Resultado Copiar(string origen, string destino, Action<double, string> avance, CancellationToken cancelar, Func<string, bool>? noPisar = null)
        {
            var r = new Resultado();
            var archivos = new List<FileInfo>();
            void Juntar(DirectoryInfo d)
            {
                try
                {
                    foreach (var f in d.GetFiles()) if (!f.Name.EndsWith(".maxicarga-tmp")) archivos.Add(f);
                    foreach (var s in d.GetDirectories()) if (!fuera.Contains(s.Name)) Juntar(s);
                }
                catch (Exception ex) { r.Errores++; r.Fallas.Add(d.FullName + ": " + ex.Message); }
            }
            avance(0, "Contando archivos…");
            Juntar(new DirectoryInfo(origen));
            long total = Math.Max(1, archivos.Sum(f => f.Length)), hecho = 0;
            var buffer = new byte[4 * 1024 * 1024];
            var reloj = Stopwatch.StartNew();
            string baseOrigen = Path.GetFullPath(origen).TrimEnd('\\') + "\\";
            foreach (var f in archivos)
            {
                cancelar.ThrowIfCancellationRequested();
                string rel = f.FullName.Substring(baseOrigen.Length);
                string dst = Path.Combine(destino, rel);
                try
                {
                    var fd = new FileInfo(dst);
                    if (fd.Exists && (fd.Length == f.Length || (noPisar != null && noPisar(rel)))) { r.Iguales++; hecho += f.Length; continue; }
                    Directory.CreateDirectory(Path.GetDirectoryName(dst)!);
                    string tmp = dst + ".maxicarga-tmp";
                    using (var i = new FileStream(f.FullName, FileMode.Open, FileAccess.Read, FileShare.Read, 1 << 16))
                    using (var o = new FileStream(tmp, FileMode.Create, FileAccess.Write, FileShare.None, 1 << 16))
                    {
                        int n;
                        while ((n = i.Read(buffer, 0, buffer.Length)) > 0)
                        {
                            cancelar.ThrowIfCancellationRequested();
                            o.Write(buffer, 0, n); hecho += n; r.Bytes += n;
                            double vel = hecho / Math.Max(1, reloj.Elapsed.TotalSeconds);
                            avance(hecho * 100.0 / total, $"{Util.Tam(hecho)} de {Util.Tam(total)} · {Util.Tam((long)vel)}/s · {Util.Falta(total - hecho, vel)} · {f.Name}");
                        }
                    }
                    if (File.Exists(dst)) File.Delete(dst);
                    File.Move(tmp, dst);
                    File.SetLastWriteTimeUtc(dst, f.LastWriteTimeUtc);
                    r.Copiados++;
                }
                catch (OperationCanceledException) { throw; }
                catch (Exception ex) { r.Errores++; r.Fallas.Add(rel + ": " + ex.Message); }
            }
            avance(100, "Listo");
            return r;
        }
    }

    // ---------------------------------------------------------------- parte con permiso de administrador
    // MaxiCarga se vuelve a abrir a sí mismo "como administrador" solo para leer o grabar el disco completo.
    // Uso interno:  --elevado leer   <disco> <bytes> <imagen> <archivoAvance>
    //               --elevado grabar <disco> <inicioRoms> <imagen> <archivoAvance>
    static class Elevado
    {
        [DllImport("kernel32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
        static extern Microsoft.Win32.SafeHandles.SafeFileHandle CreateFile(string n, uint acc, uint share, IntPtr sec, uint disp, uint flags, IntPtr t);
        [DllImport("kernel32.dll", SetLastError = true)]
        static extern bool DeviceIoControl(Microsoft.Win32.SafeHandles.SafeFileHandle h, uint code, IntPtr inb, int ins, byte[]? outb, int outs, out int ret, IntPtr ov);
        [DllImport("kernel32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
        static extern IntPtr FindFirstVolume(System.Text.StringBuilder n, int len);
        [DllImport("kernel32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
        static extern bool FindNextVolume(IntPtr h, System.Text.StringBuilder n, int len);
        [DllImport("kernel32.dll")] static extern bool FindVolumeClose(IntPtr h);

        const uint LEER = 0x80000000, ESCRIBIR = 0x40000000, COMPARTIR = 3, ABRIR = 3;
        const uint FSCTL_LOCK_VOLUME = 0x00090018, FSCTL_DISMOUNT_VOLUME = 0x00090020;
        const uint IOCTL_VOLUME_GET_VOLUME_DISK_EXTENTS = 0x00560000, IOCTL_DISK_UPDATE_PROPERTIES = 0x00070140;

        static string avanceArchivo = "";
        static void Avance(string s) { try { File.WriteAllText(avanceArchivo, s); } catch { } }

        public static int Correr(string[] a)
        {
            avanceArchivo = a[5];
            try
            {
                string modo = a[1]; int disco = int.Parse(a[2]); long numero = long.Parse(a[3]); string img = a[4];
                // Vuelve a revisar aquí, ya como administrador, que el disco sea una memoria extraíble y no el de Windows.
                var d = Discos.Extraibles().FirstOrDefault(x => x.Numero == disco);
                if (d == null) throw new Exception("El disco " + disco + " no es una memoria extraíble. No lo toco.");
                if (modo == "leer") Leer(disco, numero, img);
                else if (modo == "grabar") Grabar(d, numero, img);
                else throw new Exception("modo desconocido");
                return 0;
            }
            catch (Exception ex) { Avance("ERROR|" + ex.Message); return 1; }
        }

        static void Leer(int disco, long bytes, string img)
        {
            Directory.CreateDirectory(Path.GetDirectoryName(img)!);
            var sha = System.Security.Cryptography.SHA256.Create();
            var buffer = new byte[4 * 1024 * 1024];
            long hecho = 0; var reloj = Stopwatch.StartNew();
            using (var h = CreateFile(@"\\.\PhysicalDrive" + disco, LEER, COMPARTIR, IntPtr.Zero, ABRIR, 0, IntPtr.Zero))
            {
                if (h.IsInvalid) throw new Exception("No pude abrir el disco (error " + Marshal.GetLastWin32Error() + ")");
                using (var i = new FileStream(h, FileAccess.Read, 1))
                using (var o = new FileStream(img + ".tmp", FileMode.Create, FileAccess.Write))
                {
                    while (hecho < bytes)
                    {
                        int pedir = (int)Math.Min(buffer.Length, bytes - hecho);
                        int n = i.Read(buffer, 0, pedir);
                        if (n <= 0) break;
                        o.Write(buffer, 0, n); sha.TransformBlock(buffer, 0, n, null, 0); hecho += n;
                        Avance($"{hecho * 100.0 / bytes:0.0}|Leyendo el sistema: {Util.Tam(hecho)} de {Util.Tam(bytes)} · {Util.Falta(bytes - hecho, hecho / Math.Max(1, reloj.Elapsed.TotalSeconds))}");
                    }
                }
            }
            if (hecho != bytes) throw new Exception($"Solo se leyeron {Util.Tam(hecho)} de {Util.Tam(bytes)}");
            sha.TransformFinalBlock(buffer, 0, 0);
            if (File.Exists(img)) File.Delete(img);
            File.Move(img + ".tmp", img);
            Avance("OK|" + string.Concat(sha.Hash!.Select(b => b.ToString("x2"))));
        }

        // Bloquea y desmonta todas las unidades de ese disco para poder escribir encima.
        static List<Microsoft.Win32.SafeHandles.SafeFileHandle> Desmontar(int disco)
        {
            var abiertos = new List<Microsoft.Win32.SafeHandles.SafeFileHandle>();
            var sb = new System.Text.StringBuilder(260);
            IntPtr f = FindFirstVolume(sb, sb.Capacity);
            if (f == new IntPtr(-1)) return abiertos;
            try
            {
                do
                {
                    string vol = sb.ToString().TrimEnd('\\');
                    var h = CreateFile(vol, LEER | ESCRIBIR, COMPARTIR, IntPtr.Zero, ABRIR, 0, IntPtr.Zero);
                    if (h.IsInvalid) continue;
                    var ext = new byte[256];
                    bool enDisco = DeviceIoControl(h, IOCTL_VOLUME_GET_VOLUME_DISK_EXTENTS, IntPtr.Zero, 0, ext, ext.Length, out _, IntPtr.Zero)
                                   && BitConverter.ToInt32(ext, 0) > 0 && BitConverter.ToInt32(ext, 8) == disco;
                    if (!enDisco) { h.Dispose(); continue; }
                    DeviceIoControl(h, FSCTL_LOCK_VOLUME, IntPtr.Zero, 0, null, 0, out _, IntPtr.Zero);
                    DeviceIoControl(h, FSCTL_DISMOUNT_VOLUME, IntPtr.Zero, 0, null, 0, out _, IntPtr.Zero);
                    abiertos.Add(h);
                } while (FindNextVolume(f, sb, sb.Capacity));
            }
            finally { FindVolumeClose(f); }
            return abiertos;
        }

        static void Grabar(Discos.Disco d, long inicioRoms, string img)
        {
            long largo = new FileInfo(img).Length;
            if (largo + 1024L * 1024 * 1024 > d.Tamano) throw new Exception($"La memoria es muy chica: el sistema ocupa {Util.Tam(largo)} y la memoria tiene {Util.Tam(d.Tamano)}.");
            if (inicioRoms < largo) inicioRoms = (largo + 1048575) / 1048576 * 1048576;
            Avance("0|Preparando la memoria…");
            var bloqueos = Desmontar(d.Numero);
            var buffer = new byte[4 * 1024 * 1024];
            long hecho = 0; var reloj = Stopwatch.StartNew();
            try
            {
                using (var h = CreateFile(@"\\.\PhysicalDrive" + d.Numero, LEER | ESCRIBIR, COMPARTIR, IntPtr.Zero, ABRIR, 0, IntPtr.Zero))
                {
                    if (h.IsInvalid) throw new Exception("No pude abrir la memoria para grabar (error " + Marshal.GetLastWin32Error() + ")");
                    using (var o = new FileStream(h, FileAccess.ReadWrite, 1))
                    using (var i = new FileStream(img, FileMode.Open, FileAccess.Read))
                    {
                        int n;
                        while ((n = i.Read(buffer, 0, buffer.Length)) > 0)
                        {
                            int alineado = (n + 511) / 512 * 512;
                            if (alineado != n) Array.Clear(buffer, n, alineado - n);
                            o.Write(buffer, 0, alineado); hecho += n;
                            Avance($"{hecho * 85.0 / largo:0.0}|Grabando el sistema: {Util.Tam(hecho)} de {Util.Tam(largo)} · {Util.Falta(largo - hecho, hecho / Math.Max(1, reloj.Elapsed.TotalSeconds))}");
                        }
                        o.Flush();
                    }
                    DeviceIoControl(h, IOCTL_DISK_UPDATE_PROPERTIES, IntPtr.Zero, 0, null, 0, out _, IntPtr.Zero);
                }
            }
            finally { foreach (var b in bloqueos) b.Dispose(); }

            // La parte de juegos (EASYROMS) se vuelve a crear vacía en el resto de la memoria.
            Avance("88|Creando la parte de juegos (EASYROMS)…");
            string ps = $@"
$ErrorActionPreference='Stop'
Update-HostStorageCache; Start-Sleep 3
$p = Get-Partition -DiskNumber {d.Numero} -ErrorAction SilentlyContinue | Where-Object {{ $_.Offset -eq {inicioRoms} }}
if ($p) {{ $p | Remove-Partition -Confirm:$false; Start-Sleep 2 }}
$n = New-Partition -DiskNumber {d.Numero} -Offset {inicioRoms} -UseMaximumSize -AssignDriveLetter
Format-Volume -Partition $n -FileSystem exFAT -NewFileSystemLabel EASYROMS -Confirm:$false -Force | Out-Null
'LETRA=' + (Get-Partition -DiskNumber {d.Numero} | Where-Object {{ $_.Offset -eq {inicioRoms} }}).DriveLetter";
            var psi = new ProcessStartInfo("powershell.exe", "-NoProfile -ExecutionPolicy Bypass -Command -")
            { UseShellExecute = false, RedirectStandardInput = true, RedirectStandardOutput = true, RedirectStandardError = true, CreateNoWindow = true };
            using (var p = Process.Start(psi)!)
            {
                p.StandardInput.Write(ps); p.StandardInput.Close();
                string salida = p.StandardOutput.ReadToEnd(), err = p.StandardError.ReadToEnd();
                p.WaitForExit();
                var m = System.Text.RegularExpressions.Regex.Match(salida, @"LETRA=([A-Z])");
                if (!m.Success) throw new Exception("El sistema quedó grabado, pero no pude crear la parte de juegos: " + (err + salida).Trim());
                Avance("OK|" + m.Groups[1].Value);
            }
        }
    }

    // ---------------------------------------------------------------- pantallas
    public partial class Principal
    {
        string ajustesRuta => Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "ajustes.json");
        Dictionary<string, object> Ajustes()
        {
            try { return new System.Web.Script.Serialization.JavaScriptSerializer().Deserialize<Dictionary<string, object>>(File.ReadAllText(ajustesRuta)) ?? new Dictionary<string, object>(); }
            catch { return new Dictionary<string, object>(); }
        }
        void GuardarAjuste(string k, string v)
        {
            var a = Ajustes(); a[k] = v;
            try { File.WriteAllText(ajustesRuta, new System.Web.Script.Serialization.JavaScriptSerializer().Serialize(a)); } catch { }
        }
        string Ajuste(string k, string def) => Ajustes().TryGetValue(k, out var v) && v != null ? v.ToString()! : def;

        string? ElegirCarpeta(string titulo, string inicial)
        {
            using (var d = new System.Windows.Forms.FolderBrowserDialog { Description = titulo, ShowNewFolderButton = true, SelectedPath = Directory.Exists(inicial) ? inicial : "" })
                return d.ShowDialog() == System.Windows.Forms.DialogResult.OK ? d.SelectedPath : null;
        }

        bool trabajando;
        CancellationTokenSource? cancelarRespaldo;

        void IniciarRespaldo()
        {
            X<Button>("BotonRespaldar").Click += (s, e) => AbrirRespaldo();
            X<Button>("BotonRestaurar").Click += (s, e) => AbrirRestaurar();
            X<Button>("CerrarRespaldo").Click += (s, e) => { if (trabajando) cancelarRespaldo?.Cancel(); else X<Grid>("PanelRespaldo").Visibility = Visibility.Collapsed; };
            X<Button>("CerrarRestaurar").Click += (s, e) => { if (!trabajando) X<Grid>("PanelRestaurar").Visibility = Visibility.Collapsed; };
            X<Button>("ElegirDestSistema").Click += (s, e) => { var c = ElegirCarpeta("¿Dónde guardo el respaldo del SISTEMA OPERATIVO?", X<TextBlock>("RutaDestSistema").Text); if (c != null) { X<TextBlock>("RutaDestSistema").Text = c; GuardarAjuste("respaldoSistema", c); } };
            X<Button>("ElegirDestJuegos").Click += (s, e) => { var c = ElegirCarpeta("¿Dónde guardo el respaldo de los JUEGOS?", X<TextBlock>("RutaDestJuegos").Text); if (c != null) { X<TextBlock>("RutaDestJuegos").Text = c; GuardarAjuste("respaldoJuegos", c); } };
            X<Button>("EmpezarRespaldo").Click += async (s, e) => await RespaldarTodo();

            X<Button>("ElegirImagen").Click += (s, e) => ElegirImagen();
            X<Button>("ElegirJuegosRest").Click += (s, e) => { var c = ElegirCarpeta("Elige la carpeta del respaldo de JUEGOS", X<TextBlock>("RutaJuegosRest").Text); if (c != null) X<TextBlock>("RutaJuegosRest").Text = c; RevisarRestaurar(); };
            X<Button>("QuitarJuegosRest").Click += (s, e) => { X<TextBlock>("RutaJuegosRest").Text = ""; RevisarRestaurar(); };
            X<Button>("ActualizarDestinos").Click += (s, e) => LlenarDestinos();
            X<ComboBox>("ComboDestino").SelectionChanged += (s, e) => RevisarRestaurar();
            X<TextBox>("ConfirmarBorrar").TextChanged += (s, e) => RevisarRestaurar();
            X<Button>("EmpezarRestaurar").Click += async (s, e) => await Restaurar();
        }

        // ---------- respaldar
        void AbrirRespaldo()
        {
            if (raiz == null) { MessageBox.Show("Conecta primero la memoria que quieres respaldar.", "MaxiCarga"); return; }
            X<TextBlock>("RutaDestSistema").Text = Ajuste("respaldoSistema", @"E:\Respaldos\Sistema");
            X<TextBlock>("RutaDestJuegos").Text = Ajuste("respaldoJuegos", @"E:\Respaldos\Juegos");
            X<TextBlock>("TextoRespaldo").Text = "Memoria " + raiz.TrimEnd('\\') + ". Nada se borra: solo se lee.";
            X<ProgressBar>("BarraRespaldo").Value = 0;
            X<Button>("EmpezarRespaldo").IsEnabled = true;
            X<Grid>("PanelRespaldo").Visibility = Visibility.Visible;
        }

        async Task RespaldarTodo()
        {
            if (raiz == null) return;
            bool sis = X<CheckBox>("ChkSistema").IsChecked == true, jue = X<CheckBox>("ChkJuegos").IsChecked == true;
            if (!sis && !jue) return;
            string dSis = X<TextBlock>("RutaDestSistema").Text, dJue = X<TextBlock>("RutaDestJuegos").Text;
            var texto = X<TextBlock>("TextoRespaldo"); var barra = X<ProgressBar>("BarraRespaldo");
            string roms = raiz;
            var hu = Huella.Leer(roms);
            string modelo = X<TextBlock>("ModeloNombre").Text;
            string nombre = new string((modelo == "" ? "Consola" : modelo).Where(c => char.IsLetterOrDigit(c) || c == ' ').ToArray()).Trim() + " " + DateTime.Now.ToString("yyyy-MM-dd HHmm");
            var log = new List<string> { "RESPALDO " + DateTime.Now.ToString("s"), "equipo: " + modelo, "huella: " + (hu?["id"] ?? "(sin huella)") };
            trabajando = true; cancelarRespaldo = new CancellationTokenSource();
            X<Button>("EmpezarRespaldo").IsEnabled = false; X<Button>("CerrarRespaldo").Content = "Cancelar";
            try
            {
                if (sis)
                {
                    var part = await Task.Run(() => Discos.ParticionDe(roms[0]));
                    if (part == null) throw new Exception("No encontré en qué disco está la memoria.");
                    string carpeta = Path.Combine(dSis, "Sistema " + nombre);
                    Directory.CreateDirectory(carpeta);
                    string img = Path.Combine(carpeta, "sistema.img");
                    texto.Text = "Windows te va a pedir permiso de administrador para leer el sistema…";
                    var (ok, res) = await CorrerElevado($"leer {part.Value.disco} {part.Value.inicio} \"{img}\"", barra, texto, 1.0);
                    if (!ok) throw new Exception("Sistema: " + res);
                    long tamDisco = Discos.Extraibles().FirstOrDefault(x => x.Numero == part.Value.disco)?.Tamano ?? 0;
                    var info = new Dictionary<string, object?>
                    {
                        ["equipo"] = modelo, ["huella"] = hu?["id"], ["fecha"] = DateTime.Now.ToString("s"),
                        ["tamanoMicroSD"] = tamDisco, ["bytesSistema"] = part.Value.inicio, ["particionRoms"] = part.Value.inicio,
                        ["tamanoRoms"] = part.Value.tamano, ["sha256"] = res, ["incluyeJuegos"] = false,
                        ["nota"] = "Sistema operativo (arranque + Linux), sin la parte de juegos. Se restaura con MaxiCarga → Restaurar o cargar sistema.",
                    };
                    File.WriteAllText(Path.Combine(carpeta, "info.json"), new System.Web.Script.Serialization.JavaScriptSerializer().Serialize(info));
                    log.Add($"sistema: {img}  ({Util.Tam(part.Value.inicio)})  sha256 {res}");
                    respaldoSistema = carpeta;
                }
                if (jue)
                {
                    string carpeta = Path.Combine(dJue, "Juegos " + nombre);
                    var tok = cancelarRespaldo.Token;
                    var r = await Task.Run(() => Copiador.Copiar(roms, carpeta, (p, t) => Ventana.Dispatcher.BeginInvoke(new Action(() => { barra.Value = p; texto.Text = "Juegos: " + t; })), tok));
                    File.WriteAllText(Path.Combine(carpeta, "respaldo-maxicarga.txt"), string.Join("\r\n", log) + $"\r\njuegos: {r.Copiados} copiados, {r.Iguales} ya estaban, {r.Errores} errores\r\n" + string.Join("\r\n", r.Fallas));
                    log.Add($"juegos: {carpeta}  {r.Copiados} copiados, {r.Iguales} ya estaban, {r.Errores} errores");
                    log.AddRange(r.Fallas.Take(50));
                    if (r.Errores == 0) respaldoJuegos = carpeta;
                }
                barra.Value = 100;
                AlTerminarRespaldo();
                texto.Text = "✓ Respaldo terminado. " + (log.Any(l => l.Contains(" 0 errores")) || !jue ? "Todo bien." : "Hubo archivos con error: revisa el registro.");
            }
            catch (OperationCanceledException) { texto.Text = "Respaldo cancelado. Lo que ya se copió quedó guardado; si lo vuelves a correr sigue donde iba."; log.Add("cancelado"); }
            catch (Exception ex) { texto.Text = "No se pudo terminar: " + ex.Message; log.Add("ERROR: " + ex.Message); }
            finally
            {
                trabajando = false; X<Button>("EmpezarRespaldo").IsEnabled = true; X<Button>("CerrarRespaldo").Content = "Cerrar";
                try { Directory.CreateDirectory(Reporte.Carpeta); File.WriteAllText(Path.Combine(Reporte.Carpeta, DateTime.Now.ToString("yyyy-MM-dd_HHmmss") + "_respaldo.txt"), string.Join("\r\n", log)); } catch { }
            }
        }

        // Corre la parte de administrador y va mostrando su avance. escala: qué parte de la barra le toca.
        async Task<(bool, string)> CorrerElevado(string argumentos, ProgressBar barra, TextBlock texto, double escala)
        {
            string avance = Path.Combine(Path.GetTempPath(), "maxicarga-" + Guid.NewGuid().ToString("N") + ".txt");
            Process? p;
            try
            {
                p = Process.Start(new ProcessStartInfo(Process.GetCurrentProcess().MainModule!.FileName, $"--elevado {argumentos} \"{avance}\"")
                { UseShellExecute = true, Verb = "runas", WindowStyle = ProcessWindowStyle.Hidden });
            }
            catch (System.ComponentModel.Win32Exception ex) when (ex.NativeErrorCode == 1223) { return (false, "no se dio el permiso de administrador"); }
            if (p == null) return (false, "no se pudo iniciar");
            string ultimo = "";
            while (!p.HasExited)
            {
                await Task.Delay(500);
                try { ultimo = File.ReadAllText(avance); } catch { continue; }
                var partes = ultimo.Split(new[] { '|' }, 2);
                if (partes.Length == 2 && double.TryParse(partes[0], System.Globalization.NumberStyles.Float, System.Globalization.CultureInfo.InvariantCulture, out var pct))
                { barra.Value = pct * escala; texto.Text = partes[1]; }
            }
            try { ultimo = File.ReadAllText(avance); File.Delete(avance); } catch { }
            if (ultimo.StartsWith("OK|")) return (true, ultimo.Substring(3));
            return (false, ultimo.StartsWith("ERROR|") ? ultimo.Substring(6) : "se cerró sin terminar");
        }

        // ---------- restaurar o cargar sistema
        Dictionary<string, object>? infoImagen;

        void AbrirRestaurar()
        {
            X<TextBlock>("RutaImagen").Text = ""; X<TextBlock>("InfoImagen").Text = "Elige el archivo sistema.img de un respaldo (o un sistema MaximotOS para cargar).";
            X<TextBlock>("RutaJuegosRest").Text = ""; X<TextBox>("ConfirmarBorrar").Text = "";
            X<ProgressBar>("BarraRestaurar").Value = 0; X<TextBlock>("TextoRestaurar").Text = "";
            infoImagen = null;
            LlenarDestinos();
            X<Grid>("PanelRestaurar").Visibility = Visibility.Visible;
        }

        void ElegirImagen()
        {
            var d = new Microsoft.Win32.OpenFileDialog { Title = "Elige el sistema operativo (sistema.img)", Filter = "Sistema operativo (*.img)|*.img", InitialDirectory = Ajuste("respaldoSistema", "") };
            if (d.ShowDialog() != true) return;
            X<TextBlock>("RutaImagen").Text = d.FileName;
            infoImagen = null;
            string carpeta = Path.GetDirectoryName(d.FileName)!;
            try { infoImagen = new System.Web.Script.Serialization.JavaScriptSerializer().Deserialize<Dictionary<string, object>>(File.ReadAllText(Path.Combine(carpeta, "info.json"))); } catch { }
            string Txt(string k) => infoImagen != null && infoImagen.TryGetValue(k, out var v) && v != null ? v.ToString()! : "";
            X<TextBlock>("InfoImagen").Text = infoImagen == null
                ? $"Sistema de {Util.Tam(new FileInfo(d.FileName).Length)} (sin info.json: la parte de juegos se crea justo después)."
                : $"{(Txt("equipo") != "" ? Txt("equipo") : Txt("modelo"))} · {Txt("fecha")} · sistema de {Util.Tam(new FileInfo(d.FileName).Length)}" + (Txt("huella") != "" ? " · huella " + Txt("huella") : "");
            // Si junto al sistema hay una carpeta EASYROMS (como el respaldo del amigo), se propone para los juegos.
            string easy = Path.Combine(carpeta, "EASYROMS");
            if (X<TextBlock>("RutaJuegosRest").Text == "" && Directory.Exists(easy)) X<TextBlock>("RutaJuegosRest").Text = easy;
            RevisarRestaurar();
        }

        void LlenarDestinos()
        {
            var combo = X<ComboBox>("ComboDestino");
            try { combo.ItemsSource = Discos.Extraibles(); } catch (Exception ex) { X<TextBlock>("TextoRestaurar").Text = "No pude ver las memorias: " + ex.Message; }
            combo.SelectedIndex = -1;
            RevisarRestaurar();
        }

        void RevisarRestaurar()
        {
            var d = X<ComboBox>("ComboDestino").SelectedItem as Discos.Disco;
            string img = X<TextBlock>("RutaImagen").Text;
            string aviso = "";
            if (d != null && raiz != null && d.Letras.Contains(char.ToUpperInvariant(raiz[0])))
                aviso = "Esta es la memoria que está abierta en MaxiCarga. Respáldala primero con «Respaldar todo».";
            if (d != null && img != "" && File.Exists(img) && new FileInfo(img).Length + 1024L * 1024 * 1024 > d.Tamano)
                aviso = "Esa memoria es muy chica para este sistema.";
            X<TextBlock>("AvisoDestino").Text = aviso;
            X<Button>("EmpezarRestaurar").IsEnabled = !trabajando && d != null && File.Exists(img) && !aviso.Contains("muy chica")
                && X<TextBox>("ConfirmarBorrar").Text.Trim().ToUpperInvariant() == "BORRAR";
        }

        async Task Restaurar()
        {
            var d = (Discos.Disco)X<ComboBox>("ComboDestino").SelectedItem;
            string img = X<TextBlock>("RutaImagen").Text, juegos = X<TextBlock>("RutaJuegosRest").Text;
            var texto = X<TextBlock>("TextoRestaurar"); var barra = X<ProgressBar>("BarraRestaurar");
            if (MessageBox.Show($"Última pregunta:\n\nSe va a BORRAR todo lo que tiene:\n{d.Etiqueta}\n\ny se grabará el sistema elegido" + (juegos != "" ? " y luego los juegos." : ".") + "\n\n¿Seguro?",
                    "MaxiCarga - Restaurar", MessageBoxButton.YesNo, MessageBoxImage.Warning) != MessageBoxResult.Yes) return;
            long inicio = 0;
            if (infoImagen != null && infoImagen.TryGetValue("particionRoms", out var pr)) long.TryParse(pr?.ToString(), out inicio);
            var log = new List<string> { "RESTAURAR " + DateTime.Now.ToString("s"), "destino: " + d.Etiqueta, "sistema: " + img, "juegos: " + (juegos == "" ? "(no)" : juegos) };
            trabajando = true; X<Button>("EmpezarRestaurar").IsEnabled = false; X<Button>("CerrarRestaurar").IsEnabled = false;
            try
            {
                texto.Text = "Windows te va a pedir permiso de administrador para grabar la memoria…";
                var (ok, res) = await CorrerElevado($"grabar {d.Numero} {inicio} \"{img}\"", barra, texto, juegos == "" ? 1.0 : 0.5);
                if (!ok) throw new Exception(res);
                log.Add("sistema grabado; juegos en " + res + ":");
                if (juegos != "")
                {
                    string destino = res + ":\\";
                    for (int i = 0; i < 20 && !Directory.Exists(destino); i++) await Task.Delay(500);
                    var r = await Task.Run(() => Copiador.Copiar(juegos, destino, (p, t) => Ventana.Dispatcher.BeginInvoke(new Action(() => { barra.Value = 50 + p / 2; texto.Text = "Juegos: " + t; })), CancellationToken.None));
                    log.Add($"juegos: {r.Copiados} copiados, {r.Errores} errores"); log.AddRange(r.Fallas.Take(50));
                }
                barra.Value = 100;
                texto.Text = "✓ Listo: la memoria quedó como el respaldo. Expúlsala y ponla en la consola.";
            }
            catch (Exception ex) { texto.Text = "No se pudo terminar: " + ex.Message; log.Add("ERROR: " + ex.Message); }
            finally
            {
                trabajando = false; X<Button>("CerrarRestaurar").IsEnabled = true; X<TextBox>("ConfirmarBorrar").Text = "";
                try { Directory.CreateDirectory(Reporte.Carpeta); File.WriteAllText(Path.Combine(Reporte.Carpeta, DateTime.Now.ToString("yyyy-MM-dd_HHmmss") + "_restaurar.txt"), string.Join("\r\n", log)); } catch { }
            }
        }
    }
}
