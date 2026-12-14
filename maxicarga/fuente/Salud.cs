// MaxiCarga - Salud de la memoria: revisa si la microSD está bien, si tiene errores o si ya se está dañando,
// y la repara (chkdsk, con permiso de administrador) cuando hace falta.
//  1) Revisión rápida (sola, al conectar): recorre carpetas y archivos sin abrirlos; busca carpetas que no se
//     dejan leer, nombres rotos y juegos de 0 bytes (señales de sistema de archivos dañado), y pregunta a Windows
//     cómo ve el disco.
//  2) Revisión a fondo (botón): lee TODOS los archivos de punta a punta y mide la velocidad. Si algún archivo no
//     se puede leer, la memoria se está dañando: respaldar ya y cambiarla.
//  3) Reparar (botón, administrador): chkdsk /f. Antes pide confirmar y recomienda respaldar.
// Nada de esto borra ni formatea. chkdsk puede mover pedazos rotos a una carpeta FOUND.000: se avisa antes.
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Threading;
using System.Threading.Tasks;
using System.Windows;
using System.Windows.Controls;

namespace MaxiCarga
{
    static class Salud
    {
        public class Resultado
        {
            public int Carpetas, Archivos, CarpetasIlegibles, NombresRotos, JuegosVacios, ArchivosIlegibles;
            public long Bytes; public double MBs; public string Disco = ""; public int? Chkdsk; public string ChkdskTexto = "";
            public List<string> Detalles = new List<string>();
        }

        static readonly string[] fuera = { "System Volume Information", "$RECYCLE.BIN", "FOUND.000" };
        static readonly HashSet<string> sinJuegos = new HashSet<string>(StringComparer.OrdinalIgnoreCase)
            { "themes", "tools", "maximot-logs", "maximot-data", "bios", "backup", "ports", "downloaded_images", "downloaded_videos", "images", "videos", "manuals" };
        static readonly HashSet<string> extJuego = new HashSet<string>(StringComparer.OrdinalIgnoreCase)
            { ".zip", ".7z", ".chd", ".iso", ".cue", ".bin", ".pbp", ".cso", ".nes", ".sfc", ".smc", ".gba", ".gb", ".gbc", ".md", ".gen", ".smd", ".n64", ".z64", ".nds", ".pce", ".sms", ".gg", ".a26", ".lnx", ".ngp", ".ws", ".wsc", ".img", ".rvz" };

        // Cómo ve Windows el disco físico (lectores de SD a veces no lo saben: "desconocido")
        public static string EstadoDisco(char letra)
        {
            try
            {
                var p = Discos.ParticionDe(letra); if (p == null) return "";
                var s = new System.Management.ManagementObjectSearcher(new System.Management.ManagementScope(@"\\.\root\Microsoft\Windows\Storage"),
                    new System.Management.ObjectQuery("SELECT DeviceId, HealthStatus FROM MSFT_PhysicalDisk"));
                foreach (System.Management.ManagementObject m in s.Get())
                    if (Convert.ToString(m["DeviceId"]) == p.Value.disco.ToString())
                        switch (Convert.ToInt32(m["HealthStatus"] ?? 5)) { case 0: return "bien"; case 1: return "con advertencia"; case 2: return "mal"; default: return ""; }
            }
            catch { }
            return "";
        }

        public static Resultado Rapida(string raiz, CancellationToken c)
        {
            var r = new Resultado();
            void Recorrer(string dir, string top)
            {
                c.ThrowIfCancellationRequested();
                string[] subs, files;
                try { subs = Directory.GetDirectories(dir); files = Directory.GetFiles(dir); }
                catch (Exception ex) when (ex is IOException || ex is UnauthorizedAccessException)
                { r.CarpetasIlegibles++; if (r.Detalles.Count < 40) r.Detalles.Add("No se deja leer la carpeta: " + dir + " (" + ex.Message.Trim() + ")"); return; }
                r.Carpetas++;
                foreach (var f in files)
                {
                    r.Archivos++;
                    string n = Path.GetFileName(f);
                    if (n.Any(ch => ch < 0x20 || ch == '\uFFFD')) { r.NombresRotos++; if (r.Detalles.Count < 40) r.Detalles.Add("Nombre roto: " + f); }
                    try
                    {
                        var fi = new FileInfo(f); r.Bytes += fi.Length;
                        if (fi.Length == 0 && top != "" && !sinJuegos.Contains(top) && extJuego.Contains(fi.Extension))
                        { r.JuegosVacios++; if (r.Detalles.Count < 40) r.Detalles.Add("Juego vacío (0 bytes): " + f); }
                    }
                    catch (Exception ex) { r.ArchivosIlegibles++; if (r.Detalles.Count < 40) r.Detalles.Add("No se deja leer: " + f + " (" + ex.Message.Trim() + ")"); }
                }
                foreach (var s in subs)
                {
                    string nom = Path.GetFileName(s);
                    if (fuera.Contains(nom, StringComparer.OrdinalIgnoreCase)) continue;
                    if (nom.Any(ch => ch < 0x20 || ch == '\uFFFD')) { r.NombresRotos++; if (r.Detalles.Count < 40) r.Detalles.Add("Carpeta con nombre roto: " + s); }
                    Recorrer(s, top == "" ? nom : top);
                }
            }
            Recorrer(raiz, "");
            r.Disco = EstadoDisco(raiz[0]);
            return r;
        }

        // Lee todos los archivos completos. avance(0..1, texto)
        public static Resultado AFondo(string raiz, Action<double, string> avance, CancellationToken c)
        {
            var r = Rapida(raiz, c);
            var lista = new List<FileInfo>();
            void Juntar(DirectoryInfo d)
            {
                try
                {
                    foreach (var f in d.GetFiles()) lista.Add(f);
                    foreach (var s in d.GetDirectories()) if (!fuera.Contains(s.Name, StringComparer.OrdinalIgnoreCase)) Juntar(s);
                }
                catch { }
            }
            Juntar(new DirectoryInfo(raiz));
            long total = Math.Max(1, lista.Sum(f => { try { return f.Length; } catch { return 0L; } })), hecho = 0;
            var buf = new byte[4 << 20]; var reloj = Stopwatch.StartNew(); int malos = 0;
            foreach (var f in lista)
            {
                c.ThrowIfCancellationRequested();
                try
                {
                    using var s = new FileStream(f.FullName, FileMode.Open, FileAccess.Read, FileShare.ReadWrite, 1, FileOptions.SequentialScan);
                    int n;
                    while ((n = s.Read(buf, 0, buf.Length)) > 0)
                    {
                        hecho += n; c.ThrowIfCancellationRequested();
                        double seg = Math.Max(0.5, reloj.Elapsed.TotalSeconds), mbs = hecho / 1048576.0 / seg;
                        avance((double)hecho / total, $"Leyendo {Util.Tam(hecho)} de {Util.Tam(total)}  ·  {mbs:0} MB/s  ·  {Util.Falta(total - hecho, hecho / seg)}");
                    }
                }
                catch (OperationCanceledException) { throw; }
                catch (Exception ex)
                {
                    malos++; r.ArchivosIlegibles++;
                    if (r.Detalles.Count < 60) r.Detalles.Add("ERROR al leer: " + f.FullName + " (" + ex.Message.Trim() + ")");
                }
            }
            r.MBs = hecho / 1048576.0 / Math.Max(0.5, reloj.Elapsed.TotalSeconds);
            return r;
        }

        // ---------- parte con administrador: --elevado salud <revisar|reparar> <letra> <avance>
        public static int Elevado(string[] a)
        {
            string avance = a[4];
            void Escribir(string s) { try { File.WriteAllText(avance, s); } catch { } }
            try
            {
                string modo = a[2]; char letra = char.ToUpperInvariant(a[3][0]);
                // Ya como administrador: solo memorias extraíbles, nunca el disco de Windows
                if (!Discos.Extraibles().Any(d => d.Letras.Select(char.ToUpperInvariant).Contains(letra)))
                    throw new Exception(letra + ": no es una memoria extraíble. No la toco.");
                Escribir("10|" + (modo == "reparar" ? "Reparando la memoria (no la desconectes)…" : "Windows está revisando la memoria…"));
                var psi = new ProcessStartInfo("chkdsk.exe", modo == "reparar" ? $"{letra}: /f /x" : $"{letra}:")
                {
                    UseShellExecute = false, CreateNoWindow = true, RedirectStandardOutput = true, RedirectStandardError = true,
                    StandardOutputEncoding = System.Text.Encoding.GetEncoding(System.Globalization.CultureInfo.CurrentCulture.TextInfo.OEMCodePage),
                };
                var p = Process.Start(psi)!;
                string salida = p.StandardOutput.ReadToEnd() + p.StandardError.ReadToEnd();
                p.WaitForExit();
                Escribir("OK|" + p.ExitCode + "|" + salida);
                return 0;
            }
            catch (Exception ex) { Escribir("ERROR|" + ex.Message); return 1; }
        }
    }

    public partial class Principal
    {
        CancellationTokenSource? cancelarSalud;
        Salud.Resultado? ultimaSalud;
        bool revisandoSalud;

        void IniciarSalud()
        {
            X<Button>("BotonSaludFondo").Click += async (s, e) =>
            {
                if (revisandoSalud) { cancelarSalud?.Cancel(); return; }
                await RevisarSalud(aFondo: true);
            };
            X<Button>("BotonSaludReparar").Click += async (s, e) => await RepararMemoria();
            X<Button>("BotonSaludRespaldar").Click += (s, e) => AbrirRespaldo();
        }

        // Se llama al conectar la memoria
        async Task RevisarSalud(bool aFondo = false)
        {
            if (raiz == null) return;
            if (MemoriaRed.EsRed(raiz)) return;   // por la red del cable no se revisa la salud (sería lentísimo y chkdsk no aplica)
            string r0 = raiz;
            var tarjeta = X<Border>("TarjetaSalud"); var barra = X<ProgressBar>("BarraSalud"); var t = X<TextBlock>("TextoSalud");
            tarjeta.Visibility = Visibility.Visible;
            cancelarSalud?.Cancel(); cancelarSalud = new CancellationTokenSource(); var c = cancelarSalud.Token;
            revisandoSalud = true;
            PintarSalud("revisando", aFondo ? "Revisando la memoria a fondo" : "Revisando la memoria…", aFondo ? "Leo cada archivo para ver si alguno ya no se deja leer." : "Un momento.");
            barra.Visibility = aFondo ? Visibility.Visible : Visibility.Collapsed; barra.Value = 0;
            X<Button>("BotonSaludFondo").Content = aFondo ? "Detener" : "Revisar a fondo";
            try
            {
                var res = await Task.Run(() => aFondo
                    ? Salud.AFondo(r0, (p, txt) => Ventana.Dispatcher.BeginInvoke(new Action(() => { barra.Value = p * 100; t.Text = txt; })), c)
                    : Salud.Rapida(r0, c), c);
                if (raiz != r0) return;
                ultimaSalud = res;
                Veredicto(res, aFondo);
                GuardarSalud(res, aFondo);
            }
            catch (OperationCanceledException) { if (raiz == r0) PintarSalud("neutral", "Revisión detenida", "Puedes volver a revisarla cuando quieras."); }
            catch (Exception ex) { PintarSalud("neutral", "No pude revisar la memoria", ex.Message); }
            finally { revisandoSalud = false; barra.Visibility = Visibility.Collapsed; X<Button>("BotonSaludFondo").Content = "Revisar a fondo"; }
        }

        void Veredicto(Salud.Resultado r, bool aFondo)
        {
            var rep = X<Button>("BotonSaludReparar"); var resp = X<Button>("BotonSaludRespaldar");
            rep.Visibility = Visibility.Collapsed; resp.Visibility = Visibility.Collapsed;
            string datos = $"{r.Archivos:N0} archivos en {r.Carpetas:N0} carpetas" + (r.MBs > 0 ? $"  ·  lee a {r.MBs:0} MB/s" : "") + (r.Disco != "" ? $"  ·  Windows la ve {r.Disco}" : "");
            if (r.ArchivosIlegibles > 0 && aFondo || r.Disco == "mal")
            {
                PintarSalud("mal", "Esta memoria se está dañando",
                    $"{r.ArchivosIlegibles} archivos ya no se dejan leer. Respalda ya lo que se pueda y cámbiala por una nueva; luego cargas todo en la nueva.\n{datos}");
                resp.Visibility = Visibility.Visible; rep.Visibility = Visibility.Visible;
            }
            else if (r.CarpetasIlegibles > 0 || r.NombresRotos > 0 || r.ArchivosIlegibles > 0 || r.JuegosVacios > 3 || r.Chkdsk == 3 || r.Disco == "con advertencia")
            {
                var partes = new List<string>();
                if (r.CarpetasIlegibles > 0) partes.Add($"{r.CarpetasIlegibles} carpetas no se dejan leer");
                if (r.NombresRotos > 0) partes.Add($"{r.NombresRotos} nombres rotos");
                if (r.ArchivosIlegibles > 0) partes.Add($"{r.ArchivosIlegibles} archivos no se dejan leer");
                if (r.JuegosVacios > 3) partes.Add($"{r.JuegosVacios} juegos vacíos (0 bytes)");
                if (r.Chkdsk == 3) partes.Add("Windows encontró errores");
                if (r.Disco == "con advertencia") partes.Add("Windows le ve una advertencia");
                PintarSalud("aviso", "La memoria necesita reparación",
                    string.Join(", ", partes) + ". Te recomiendo respaldar y luego repararla. " + (aFondo ? "" : "Revisar a fondo te dice si además se está dañando.") + $"\n{datos}");
                resp.Visibility = Visibility.Visible; rep.Visibility = Visibility.Visible;
            }
            else
            {
                PintarSalud("bien", aFondo ? "Memoria sana: se leyó completa sin errores" : "Memoria en buen estado",
                    (aFondo ? (r.MBs > 0 && r.MBs < 5 ? "Lee lento: puede ser una memoria vieja o de baja calidad. " : "") : "Revisión rápida sin problemas. ") + datos);
            }
        }

        void PintarSalud(string estado, string titulo, string texto)
        {
            var (color, icono) = estado switch
            {
                "bien" => ("#1F9D5B", "\uE73E"), "aviso" => ("#F08A24", "\uE7BA"), "mal" => ("#E5273F", "\uE783"),
                "revisando" => ("#5B3FD9", "\uE9D9"), _ => ("#6B6384", "\uE946")
            };
            X<Border>("FondoSalud").Background = Util.Pincel(color);
            X<TextBlock>("IconoSalud").Text = icono;
            X<TextBlock>("TituloSalud").Text = titulo;
            X<TextBlock>("TextoSalud").Text = texto;
        }

        void GuardarSalud(Salud.Resultado r, bool aFondo)
        {
            try
            {
                var l = new List<string> { $"SALUD DE LA MEMORIA {(aFondo ? "(a fondo)" : "(rápida)")} {DateTime.Now:s}", "memoria: " + raiz,
                    $"carpetas={r.Carpetas} archivos={r.Archivos} bytes={r.Bytes} carpetasIlegibles={r.CarpetasIlegibles} nombresRotos={r.NombresRotos} juegosVacios={r.JuegosVacios} archivosIlegibles={r.ArchivosIlegibles} MBs={r.MBs:0.0} disco={r.Disco} chkdsk={r.Chkdsk}" };
                l.AddRange(r.Detalles);
                if (r.ChkdskTexto != "") { l.Add("-- chkdsk"); l.Add(r.ChkdskTexto); }
                Directory.CreateDirectory(Reporte.Carpeta);
                File.WriteAllText(Path.Combine(Reporte.Carpeta, DateTime.Now.ToString("yyyy-MM-dd_HHmmss") + "_salud-memoria.txt"), string.Join("\r\n", l));
            }
            catch { }
        }

        async Task RepararMemoria()
        {
            if (raiz == null) return;
            var r = MessageBox.Show(Ventana,
                "Voy a reparar la memoria con la herramienta de Windows (chkdsk).\n\n" +
                "• No la formatea ni borra tus juegos.\n" +
                "• Si encuentra pedazos rotos, los pasa a una carpeta FOUND.000.\n" +
                "• Windows te pedirá permiso de administrador.\n" +
                "• No desconectes la memoria hasta que termine.\n\n" +
                "Si la memoria se está dañando, primero respáldala (botón Respaldar).\n\n¿Reparar ahora?",
                "Reparar la memoria", MessageBoxButton.YesNo, MessageBoxImage.Warning, MessageBoxResult.No);
            if (r != MessageBoxResult.Yes) return;
            cancelarSalud?.Cancel(); portadas?.Cancelar.Cancel();
            var barra = X<ProgressBar>("BarraSalud"); var t = X<TextBlock>("TextoSalud");
            PintarSalud("revisando", "Reparando la memoria", "No la desconectes…");
            barra.Visibility = Visibility.Visible; barra.IsIndeterminate = true;
            X<Button>("BotonSaludReparar").IsEnabled = false;
            char letra = raiz[0];
            try
            {
                await Task.Delay(800);   // que se suelten los archivos abiertos
                var (ok, txt) = await CorrerElevado($"salud reparar {letra}", barra, t, 1);
                if (!ok) { PintarSalud("aviso", "No se pudo reparar", txt); return; }
                var partes = txt.Split(new[] { '|' }, 2);
                int codigo = int.TryParse(partes[0], out var k) ? k : -1;
                if (ultimaSalud != null) { ultimaSalud.Chkdsk = codigo; ultimaSalud.ChkdskTexto = partes.Length > 1 ? partes[1] : ""; GuardarSalud(ultimaSalud, false); }
                PintarSalud(codigo <= 2 ? "bien" : "aviso",
                    codigo == 0 ? "Revisada: Windows no encontró errores" : codigo <= 2 ? "✓ Memoria reparada" : "Windows no pudo repararla completa",
                    codigo <= 2 ? "Vuelvo a revisarla en un momento." : "Respáldala y cámbiala por una nueva. El detalle quedó en Ver reportes.");
                if (codigo <= 2) { await Task.Delay(1500); await RevisarSalud(); }
            }
            finally { barra.IsIndeterminate = false; barra.Visibility = Visibility.Collapsed; X<Button>("BotonSaludReparar").IsEnabled = true; }
        }
    }
}
