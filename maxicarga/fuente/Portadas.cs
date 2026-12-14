// Portadas: busca en internet la imagen de cada juego que no tenga y la guarda en la memoria.
// Fuente: colección abierta de libretro (la que usa RetroArch), en GitHub. Solo se bajan imágenes.
// Se guardan como <consola>\downloaded_images\<nombre del juego>.png, igual que las que trae la consola de fábrica,
// así el menú de la consola las encuentra sin tocar gamelist.xml. Nunca se pisa una portada que ya exista.
using System;
using System.Collections.Concurrent;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Net;
using System.Text;
using System.Threading;
using System.Threading.Tasks;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Media.Imaging;

namespace MaxiCarga
{
    static class Portadas
    {
        const string Org = "libretro-thumbnails";
        static readonly string[] Imagen = { ".png", ".jpg", ".jpeg" };
        public static string Cache => Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "cache", "portadas");

        // carpeta de la consola -> colección de libretro
        static readonly Dictionary<string, string> Repo = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase)
        {
            ["nes"] = "Nintendo - Nintendo Entertainment System", ["famicom"] = "Nintendo - Nintendo Entertainment System",
            ["fds"] = "Nintendo - Family Computer Disk System",
            ["snes"] = "Nintendo - Super Nintendo Entertainment System", ["sfc"] = "Nintendo - Super Nintendo Entertainment System",
            ["snes-hacks"] = "Nintendo - Super Nintendo Entertainment System", ["snesmsu1"] = "Nintendo - Super Nintendo Entertainment System",
            ["sufami"] = "Nintendo - Sufami Turbo", ["satellaview"] = "Nintendo - Satellaview",
            ["n64"] = "Nintendo - Nintendo 64", ["n64dd"] = "Nintendo - Nintendo 64DD",
            ["gb"] = "Nintendo - Game Boy", ["gbc"] = "Nintendo - Game Boy Color", ["sgb"] = "Nintendo - Game Boy",
            ["gba"] = "Nintendo - Game Boy Advance", ["nds"] = "Nintendo - Nintendo DS", ["3ds"] = "Nintendo - Nintendo 3DS",
            ["virtualboy"] = "Nintendo - Virtual Boy", ["pokemonmini"] = "Nintendo - Pokemon Mini",
            ["gc"] = "Nintendo - GameCube", ["wii"] = "Nintendo - Wii", ["gameandwatch"] = "Handheld Electronic Game",
            ["genesis"] = "Sega - Mega Drive - Genesis", ["megadrive"] = "Sega - Mega Drive - Genesis", ["msumd"] = "Sega - Mega Drive - Genesis",
            ["mastersystem"] = "Sega - Master System - Mark III", ["gamegear"] = "Sega - Game Gear", ["sg-1000"] = "Sega - SG-1000",
            ["segacd"] = "Sega - Mega-CD - Sega CD", ["sega32x"] = "Sega - 32X", ["saturn"] = "Sega - Saturn",
            ["dreamcast"] = "Sega - Dreamcast", ["pico"] = "Sega - PICO",
            ["psx"] = "Sony - PlayStation", ["psp"] = "Sony - PlayStation Portable", ["pspminis"] = "Sony - PlayStation Portable", ["ps2"] = "Sony - PlayStation 2",
            ["pcengine"] = "NEC - PC Engine - TurboGrafx 16", ["turbografx"] = "NEC - PC Engine - TurboGrafx 16",
            ["pcenginecd"] = "NEC - PC Engine CD - TurboGrafx-CD", ["turbografxcd"] = "NEC - PC Engine CD - TurboGrafx-CD",
            ["supergrafx"] = "NEC - PC Engine SuperGrafx", ["pcfx"] = "NEC - PC-FX", ["pc98"] = "NEC - PC-98",
            ["ngp"] = "SNK - Neo Geo Pocket", ["ngpc"] = "SNK - Neo Geo Pocket Color", ["neogeocd"] = "SNK - Neo Geo CD",
            ["atari2600"] = "Atari - 2600", ["atari5200"] = "Atari - 5200", ["atari7800"] = "Atari - 7800",
            ["atarilynx"] = "Atari - Lynx", ["atarijaguar"] = "Atari - Jaguar", ["atarist"] = "Atari - ST", ["atari800"] = "Atari - 8-bit Family",
            ["wonderswan"] = "Bandai - WonderSwan", ["wonderswancolor"] = "Bandai - WonderSwan Color",
            ["coleco"] = "Coleco - ColecoVision", ["intellivision"] = "Mattel - Intellivision", ["vectrex"] = "GCE - Vectrex",
            ["odyssey2"] = "Magnavox - Odyssey2", ["channelf"] = "Fairchild - Channel F", ["advision"] = "Entex - Adventure Vision",
            ["supervision"] = "Watara - Supervision", ["scv"] = "Epoch - Super Cassette Vision", ["3do"] = "The 3DO Company - 3DO",
            ["msx"] = "Microsoft - MSX", ["msx2"] = "Microsoft - MSX2", ["c64"] = "Commodore - 64", ["vic20"] = "Commodore - VIC-20",
            ["amiga"] = "Commodore - Amiga", ["amigacd32"] = "Commodore - CD32", ["amstradcpc"] = "Amstrad - CPC", ["gx4000"] = "Amstrad - GX4000",
            ["zxspectrum"] = "Sinclair - ZX Spectrum", ["zx81"] = "Sinclair - ZX 81", ["x68000"] = "Sharp - X68000", ["x1"] = "Sharp - X1",
            ["dos"] = "DOS", ["scummvm"] = "ScummVM", ["tic80"] = "TIC-80", ["wasm4"] = "WASM-4", ["arduboy"] = "Arduboy Inc - Arduboy",
            ["lowresnx"] = "LowRes NX", ["vircon32"] = "Vircon32", ["naomi"] = "Sega - Naomi", ["atomiswave"] = "Atomiswave",
        };
        // arcade: el archivo se llama con el nombre corto (005.zip); esas portadas están por nombre corto
        static readonly HashSet<string> Arcade = new HashSet<string>(StringComparer.OrdinalIgnoreCase)
            { "mame2003", "mame", "mame2000", "mame2010", "arcade", "fbneo", "cps1", "cps2", "cps3", "hbmame", "neogeo" };
        const string RepoArcade = "mame2003-plus-thumbnail-sources";

        public static bool Tiene(string carpeta) => Repo.ContainsKey(carpeta) || Arcade.Contains(carpeta);

        // ¿Ya tiene portada este juego? (archivo = ruta completa del juego dentro de la carpeta de la consola)
        public static string? Existente(string dirConsola, string archivo)
        {
            string rel = Relativa(dirConsola, archivo);
            foreach (var carpetaImg in new[] { "downloaded_images", "images" })
                foreach (var ext in Imagen)
                {
                    string p = Path.Combine(dirConsola, carpetaImg, rel + ext);
                    if (File.Exists(p)) return p;
                    if (carpetaImg == "images") { p = Path.Combine(dirConsola, carpetaImg, rel + "-image" + ext); if (File.Exists(p)) return p; }
                }
            return null;
        }
        public static string Destino(string dirConsola, string archivo) => Path.Combine(dirConsola, "downloaded_images", Relativa(dirConsola, archivo) + ".png");

        static string Relativa(string dirConsola, string archivo)
        {
            string rel = archivo.Substring(dirConsola.TrimEnd('\\').Length).TrimStart('\\');
            string d = Path.GetDirectoryName(rel) ?? "";
            return Path.Combine(d, Path.GetFileNameWithoutExtension(rel));
        }

        // ---------------------------------------------------------- nombres
        public static string Limpio(string s)
        {
            s = s.ToLowerInvariant().Replace("&", " and ").Replace("_", " ");
            var sb = new StringBuilder();
            foreach (var ch in s.Normalize(NormalizationForm.FormD))
            {
                if (CharUnicodeInfo.GetUnicodeCategory(ch) == UnicodeCategory.NonSpacingMark) continue;
                if (char.IsLetterOrDigit(ch)) sb.Append(ch);
            }
            return sb.ToString();
        }
        // "Legend of Zelda, The - A Link (USA) [!]" -> "legendofzeldathealink"... sin regiones ni etiquetas
        public static string Base(string s)
        {
            int i = s.IndexOfAny(new[] { '(', '[' });
            if (i > 0) s = s.Substring(0, i);
            s = s.Trim();
            // "Nombre, The" y "The Nombre" se vuelven iguales
            foreach (var art in new[] { ", the", ", a", ", el", ", la", ", los", ", las" })
            {
                int k = s.ToLowerInvariant().IndexOf(art + " ", StringComparison.Ordinal);
                if (s.ToLowerInvariant().EndsWith(art)) s = s.Substring(0, s.Length - art.Length);
                else if (k > 0) s = s.Remove(k, art.Length);
            }
            if (s.StartsWith("The ", StringComparison.OrdinalIgnoreCase)) s = s.Substring(4);
            return Limpio(s);
        }
        static int Preferencia(string nombre, string juego)
        {
            string n = nombre.ToLowerInvariant(), j = juego.ToLowerInvariant();
            int p = 0;
            foreach (var (tag, alias) in new[] { ("usa", "(u)"), ("europe", "(e)"), ("japan", "(j)"), ("brazil", "(br)"), ("spain", "(s)"), ("world", "(w)") })
                if ((j.Contains(tag) || j.Contains(alias)) && n.Contains(tag)) p += 50;
            if (n.Contains("(usa")) p += 12; else if (n.Contains("(world")) p += 10; else if (n.Contains("(europe")) p += 8; else if (n.Contains("(japan")) p += 5;
            foreach (var malo in new[] { "beta", "proto", "demo", "sample", "pirate", "unl", "hack", "kiosk" }) if (n.Contains(malo)) p -= 20;
            return p - n.Length / 10;
        }

        // ---------------------------------------------------------- índice de una colección
        class Indice
        {
            public string Repo = "", Carpeta = "";
            public Dictionary<string, string> Exacto = new Dictionary<string, string>();
            public Dictionary<string, List<string>> PorBase = new Dictionary<string, List<string>>();
            public HashSet<string> Corto = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        }
        static readonly ConcurrentDictionary<string, Indice?> indices = new ConcurrentDictionary<string, Indice?>();

        // Al empezar otra vuelta se vuelven a intentar las colecciones que fallaron (sin internet, límite de GitHub)
        public static void OlvidarFallidas() { foreach (var k in indices.Where(p => p.Value == null).Select(p => p.Key).ToList()) indices.TryRemove(k, out _); UltimoError = ""; }

        // Portadas que ya hay en una consola: rutas relativas sin extensión, en minúsculas
        public static Dictionary<string, string> Hechas(string dirConsola)
        {
            var res = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);
            foreach (var c in new[] { "downloaded_images", "images" })
            {
                string d = Path.Combine(dirConsola, c);
                if (!Directory.Exists(d)) continue;
                try
                {
                    foreach (var f in Directory.EnumerateFiles(d, "*", SearchOption.AllDirectories))
                    {
                        if (!Imagen.Contains(Path.GetExtension(f).ToLowerInvariant())) continue;
                        string rel = f.Substring(d.Length + 1);
                        rel = Path.Combine(Path.GetDirectoryName(rel) ?? "", Path.GetFileNameWithoutExtension(rel));
                        if (c == "images" && rel.EndsWith("-image", StringComparison.OrdinalIgnoreCase)) rel = rel.Substring(0, rel.Length - 6);
                        if (!res.ContainsKey(rel)) res[rel] = f;
                    }
                }
                catch { }
            }
            return res;
        }
        public static string RelSinExt(string dirConsola, string archivo) => Relativa(dirConsola, archivo);

        static Indice? Cargar(string repo, string carpeta)
        {
            return indices.GetOrAdd(repo + "|" + carpeta, _ =>
            {
                var nombres = Lista(repo, carpeta);
                if (nombres == null) return null;
                var ix = new Indice { Repo = repo, Carpeta = carpeta };
                foreach (var n in nombres)
                {
                    ix.Corto.Add(n);
                    string e = Limpio(n); if (!ix.Exacto.ContainsKey(e)) ix.Exacto[e] = n;
                    string b = Base(n); if (!ix.PorBase.TryGetValue(b, out var l)) ix.PorBase[b] = l = new List<string>(); l.Add(n);
                }
                return ix;
            });
        }

        // Lista de imágenes de una carpeta de la colección (se guarda 30 días en cache\portadas)
        static List<string>? Lista(string repo, string carpeta)
        {
            string archivo = Path.Combine(Cache, (repo + "__" + carpeta).Replace(' ', '_') + ".txt");
            try
            {
                if (File.Exists(archivo) && (DateTime.Now - File.GetLastWriteTime(archivo)).TotalDays < 30)
                    return File.ReadAllLines(archivo, Encoding.UTF8).Where(l => l != "").ToList();
                string url = $"https://api.github.com/repos/{Org}/{repo.Replace(' ', '_')}/git/trees/master:{Uri.EscapeDataString(carpeta)}";
                string json = Encoding.UTF8.GetString(Bajar(url, true)!);
                var ser = new System.Web.Script.Serialization.JavaScriptSerializer { MaxJsonLength = int.MaxValue };
                var d = ser.Deserialize<Dictionary<string, object>>(json);
                var res = new List<string>();
                if (d.TryGetValue("tree", out var t) && t is System.Collections.ArrayList arr)
                    foreach (Dictionary<string, object> it in arr)
                    {
                        string p = it["path"]?.ToString() ?? "";
                        if (p.EndsWith(".png", StringComparison.OrdinalIgnoreCase)) res.Add(p.Substring(0, p.Length - 4));
                    }
                Directory.CreateDirectory(Cache);
                File.WriteAllLines(archivo, res, new UTF8Encoding(false));
                return res;
            }
            catch (Exception ex)
            {
                if (File.Exists(archivo)) return File.ReadAllLines(archivo, Encoding.UTF8).ToList(); // vieja, pero sirve
                UltimoError = ex.Message.Contains("403") ? "GitHub pidió esperar (límite de consultas); sigo en un rato" : ex.Message;
                return null;
            }
        }
        public static string UltimoError = "";

        static byte[]? Bajar(string url, bool api)
        {
            var req = (HttpWebRequest)WebRequest.Create(url);
            req.UserAgent = "MaxiCarga";
            req.Timeout = api ? 60000 : 30000; req.ReadWriteTimeout = 60000;
            if (api) req.Accept = "application/vnd.github+json";
            try
            {
                using (var r = (HttpWebResponse)req.GetResponse())
                using (var s = r.GetResponseStream())
                using (var m = new MemoryStream()) { s!.CopyTo(m); return m.ToArray(); }
            }
            catch (WebException ex) when (!api && ex.Response is HttpWebResponse h && h.StatusCode == HttpStatusCode.NotFound) { return null; }
        }

        // Busca la mejor imagen para un juego. Devuelve la URL o null.
        public static string? Buscar(string carpeta, string archivo, string? nombreLista)
        {
            if (Arcade.Contains(carpeta))
            {
                string corto = Path.GetFileNameWithoutExtension(archivo);
                foreach (var c in new[] { "flyers", "titles" })
                {
                    var ix = Cargar(RepoArcade, c);
                    if (ix != null && ix.Corto.Contains(corto)) return Url(RepoArcade, c, corto.ToLowerInvariant());
                }
                return null;
            }
            if (!Repo.TryGetValue(carpeta, out var repo)) return null;
            foreach (var c in new[] { "Named_Boxarts", "Named_Titles" })
            {
                var ix = Cargar(repo, c);
                if (ix == null) continue;
                string archivoSinExt = Path.GetFileNameWithoutExtension(archivo);
                // cartuchos con número al inicio ("0083 Top racing car", "135 Street Fighter III"): al final se prueba sin el número
                var sinNumero = System.Text.RegularExpressions.Regex.Match(archivoSinExt, @"^\d{1,4}[\s._-]+(\D.*)$");
                foreach (var nombre in new[] { archivoSinExt, nombreLista, sinNumero.Success ? sinNumero.Groups[1].Value : null })
                {
                    if (string.IsNullOrWhiteSpace(nombre)) continue;
                    if (ix.Exacto.TryGetValue(Limpio(nombre!), out var n)) return Url(repo, c, n);
                    string b = Base(nombre!);
                    if (b.Length >= 3 && ix.PorBase.TryGetValue(b, out var l))
                        return Url(repo, c, l.OrderByDescending(x => Preferencia(x, nombre!)).First());
                }
            }
            return null;
        }
        static string Url(string repo, string carpeta, string nombre) =>
            $"https://raw.githubusercontent.com/{Org}/{repo.Replace(' ', '_')}/master/{carpeta}/{Uri.EscapeDataString(nombre)}.png";

        // Baja, achica (máx. 256 x 340, como las de fábrica) y guarda como PNG sin dejar archivos a medias.
        public static bool Guardar(string url, string destino)
        {
            var bytes = Bajar(url, false);
            if (bytes == null || bytes.Length < 200) return false;
            BitmapSource img;
            using (var ms = new MemoryStream(bytes))
            {
                var dec = BitmapDecoder.Create(ms, BitmapCreateOptions.PreservePixelFormat, BitmapCacheOption.OnLoad);
                img = dec.Frames[0];
            }
            double esc = Math.Min(1.0, Math.Min(256.0 / img.PixelWidth, 340.0 / img.PixelHeight));
            if (esc < 1.0) img = new TransformedBitmap(img, new ScaleTransform(esc, esc));
            if (img.Format != PixelFormats.Bgra32 && img.Format != PixelFormats.Bgr32) img = new FormatConvertedBitmap(img, PixelFormats.Bgra32, null, 0);
            // 256 colores, como las de fábrica: pesan la tercera parte y en la pantallita no se nota
            try { var wb = new WriteableBitmap(img); img = new FormatConvertedBitmap(wb, PixelFormats.Indexed8, new BitmapPalette(wb, 256), 0); } catch { }
            var enc = new PngBitmapEncoder(); enc.Frames.Add(BitmapFrame.Create(img));
            Directory.CreateDirectory(Path.GetDirectoryName(destino)!);
            string tmp = destino + ".maxicarga-tmp";
            using (var f = new FileStream(tmp, FileMode.Create, FileAccess.Write)) enc.Save(f);
            if (File.Exists(destino)) { File.Delete(tmp); return true; }   // otra vuelta ya la puso: no se pisa
            File.Move(tmp, destino);
            return true;
        }

        // ---------------------------------------------------------- juegos que no se encontraron (no se repiten en 7 días)
        static readonly object candado = new object();
        static Dictionary<string, DateTime>? sinPortada;
        static string RutaSin => Path.Combine(Cache, "sin-portada.txt");
        public static bool BuscadoHaceRato(string clave)
        {
            lock (candado)
            {
                if (sinPortada == null)
                {
                    sinPortada = new Dictionary<string, DateTime>();
                    try
                    {
                        foreach (var l in File.ReadAllLines(RutaSin, Encoding.UTF8))
                        {
                            int i = l.IndexOf('\t');
                            if (i > 0 && DateTime.TryParse(l.Substring(0, i), CultureInfo.InvariantCulture, DateTimeStyles.None, out var f)) sinPortada[l.Substring(i + 1)] = f;
                        }
                    }
                    catch { }
                }
                return sinPortada.TryGetValue(clave, out var d) && (DateTime.Now - d).TotalDays < 7;
            }
        }
        public static void NoEncontrado(string clave) { lock (candado) { sinPortada ??= new Dictionary<string, DateTime>(); sinPortada[clave] = DateTime.Now; } }
        public static void GuardarNoEncontrados()
        {
            lock (candado)
            {
                if (sinPortada == null) return;
                try { Directory.CreateDirectory(Cache); File.WriteAllLines(RutaSin, sinPortada.Where(k => (DateTime.Now - k.Value).TotalDays < 7).Select(k => k.Value.ToString("s", CultureInfo.InvariantCulture) + "\t" + k.Key), new UTF8Encoding(false)); } catch { }
            }
        }

        // Nombres bonitos de gamelist.xml (path -> name), para buscar mejor
        public static Dictionary<string, string> NombresLista(string dirConsola)
        {
            var res = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);
            try
            {
                string gl = Path.Combine(dirConsola, "gamelist.xml");
                if (!File.Exists(gl)) return res;
                var doc = new System.Xml.XmlDocument(); doc.Load(gl);
                foreach (System.Xml.XmlNode g in doc.SelectNodes("/gameList/game")!)
                {
                    string p = g.SelectSingleNode("path")?.InnerText.Trim() ?? "", n = g.SelectSingleNode("name")?.InnerText.Trim() ?? "";
                    if (p.StartsWith("./")) p = p.Substring(2);
                    if (p != "" && n != "") res[p.Replace('/', '\\')] = n;
                }
            }
            catch { }
            return res;
        }
    }

    // Un trabajo de portadas en segundo plano (uno a la vez)
    class TrabajoPortadas
    {
        public int Total, Hechas, Puestas, Faltaron;
        public string Consola = "", Estado = "Revisando qué juegos no tienen portada…";
        public bool Terminado;
        public object? Tag;
        public readonly CancellationTokenSource Cancelar = new CancellationTokenSource();
        public Task? Tarea;
        readonly System.Diagnostics.Stopwatch reloj = new System.Diagnostics.Stopwatch();

        public string Falta()
        {
            if (Hechas < 10 || reloj.Elapsed.TotalSeconds < 5) return "calculando el tiempo…";
            double seg = (Total - Hechas) * reloj.Elapsed.TotalSeconds / Hechas;
            return seg < 60 ? "casi listo" : seg < 3600 ? $"faltan unos {Math.Ceiling(seg / 60)} min" : $"faltan unas {Math.Floor(seg / 3600)} h {Math.Ceiling(seg % 3600 / 60)} min";
        }

        public void Iniciar(string raiz, IEnumerable<Sistema> sistemas, Func<Sistema, string, bool> esJuego, Func<string, bool, IEnumerable<string>> archivos)
        {
            var lista = sistemas.ToList();
            Tarea = Task.Run(() =>
            {
                try { Correr(raiz, lista, esJuego, archivos); }
                catch (Exception ex) { Estado = "Se detuvo: " + ex.Message; }
                finally { Portadas.GuardarNoEncontrados(); Terminado = true; }
            });
        }

        void Correr(string raiz, List<Sistema> sistemas, Func<Sistema, string, bool> esJuego, Func<string, bool, IEnumerable<string>> archivos)
        {
            Portadas.OlvidarFallidas();
            ServicePointManager.SecurityProtocol |= SecurityProtocolType.Tls12;
            ServicePointManager.DefaultConnectionLimit = Math.Max(ServicePointManager.DefaultConnectionLimit, 8);
            var cancel = Cancelar.Token;
            // 1. qué falta
            var pendientes = new List<(Sistema s, string dir, string archivo, string? nombre)>();
            foreach (var s in sistemas)
            {
                if (cancel.IsCancellationRequested) return;
                if (!Portadas.Tiene(s.Carpeta)) continue;
                string dir = Path.Combine(raiz, s.Carpeta.Replace('/', '\\'));
                if (!Directory.Exists(dir)) continue;
                Dictionary<string, string>? nombres = null;
                var ya = Portadas.Hechas(dir);
                foreach (var a in archivos(dir, true))
                {
                    if (!esJuego(s, a) || ya.ContainsKey(Portadas.RelSinExt(dir, a))) continue;
                    if (Portadas.BuscadoHaceRato(s.Carpeta + "|" + a.Substring(dir.Length))) continue;
                    nombres ??= Portadas.NombresLista(dir);
                    nombres.TryGetValue(a.Substring(dir.Length).TrimStart('\\'), out var n);
                    pendientes.Add((s, dir, a, n));
                }
            }
            Total = pendientes.Count;
            if (Total == 0) { Estado = "Todos tus juegos ya tienen portada (las que existen)."; return; }
            reloj.Start();
            // 2. buscar y bajar, 6 a la vez; una consola tras otra (empieza por la que tiene más juegos sin portada)
            foreach (var grupo in pendientes.GroupBy(p => p.s.Carpeta).OrderByDescending(g => g.Count()))
            {
                if (cancel.IsCancellationRequested) break;
                Consola = grupo.First().s.Nombre;
                Estado = "Buscando portadas";
                try
                {
                    Parallel.ForEach(grupo, new ParallelOptions { MaxDegreeOfParallelism = 6, CancellationToken = cancel }, p =>
                    {
                        string clave = p.s.Carpeta + "|" + p.archivo.Substring(p.dir.Length);
                        bool ok = false;
                        try
                        {
                            string? url = Portadas.Buscar(p.s.Carpeta, p.archivo, p.nombre);
                            if (url != null && Directory.Exists(raiz)) ok = Portadas.Guardar(url, Portadas.Destino(p.dir, p.archivo));
                        }
                        catch { }
                        if (ok) Interlocked.Increment(ref Puestas); else { Interlocked.Increment(ref Faltaron); if (Portadas.UltimoError == "") Portadas.NoEncontrado(clave); }
                        Interlocked.Increment(ref Hechas);
                    });
                }
                catch (OperationCanceledException) { break; }
                if (!Directory.Exists(raiz)) { Estado = "Se desconectó la memoria."; return; }
                if (Portadas.UltimoError != "") { Estado = Portadas.UltimoError; Portadas.UltimoError = ""; }
            }
            Estado = cancel.IsCancellationRequested ? "En pausa. Las que faltan se ponen la próxima vez." : $"¡Listo! Puse {Puestas:N0} portadas nuevas.";
        }
    }

    // ---------------------------------------------------------------- en la ventana
    public partial class Principal
    {
        public static bool SinPortadas;          // --sin-portadas (para pruebas: no escribe en la memoria)
        TrabajoPortadas? portadas;
        bool expulsarAlTerminar, rehacerPortadas;
        System.Windows.Threading.DispatcherTimer? relojPortadas;
        bool PortadasAuto => !SinPortadas && Ajuste("portadasAuto", "si") == "si";

        void IniciarPortadasUI()
        {
            var chk = X<System.Windows.Controls.CheckBox>("ChkPortadasAuto");
            chk.IsChecked = PortadasAuto;
            chk.Click += (s, e) => { GuardarAjuste("portadasAuto", chk.IsChecked == true ? "si" : "no"); if (chk.IsChecked == true) IniciarPortadas(); };
            X<System.Windows.Controls.Button>("BotonPortadas").Click += async (s, e) =>
            {
                if (portadas != null && !portadas.Terminado) { await DetenerPortadas(); }
                else IniciarPortadas(forzar: true);
            };
            X<System.Windows.Controls.Button>("BotonPortadasConsola").Click += (s, e) =>
            {
                if (consolaAbierta == null) return;
                IniciarPortadas(forzar: true, solo: consolaAbierta.Sistema);
            };
            X<System.Windows.Controls.Button>("BotonDetenerPortadas").Click += async (s, e) =>
            {
                if (portadas != null && !portadas.Terminado) { expulsarAlTerminar = false; await DetenerPortadas(); }
                else if (portadas != null && portadas.Cancelar.IsCancellationRequested) IniciarPortadas(forzar: true);   // "Seguir"
                else X<System.Windows.Controls.Border>("TarjetaPortadas").Visibility = System.Windows.Visibility.Collapsed;  // "Ocultar"
            };
            X<System.Windows.Controls.Border>("ChipMemoria").MouseLeftButtonUp += (s, e) => { if (raiz != null && paso < 0) Vista("juegos"); };
            relojPortadas = new System.Windows.Threading.DispatcherTimer { Interval = TimeSpan.FromMilliseconds(700) };
            relojPortadas.Tick += (s, e) => PintarPortadas();
            relojPortadas.Start();
            PintarPortadas();
        }

        void IniciarPortadas(bool forzar = false, Sistema? solo = null)
        {
            if (raiz == null || cargando || (!forzar && !PortadasAuto)) return;
            if (portadas != null && !portadas.Terminado) { rehacerPortadas = true; return; }
            portadas = new TrabajoPortadas();
            var lista = solo != null ? new List<Sistema> { solo } : Catalogo.Sistemas.ToList();
            portadas.Iniciar(raiz, lista, (s, f) => Catalogo.EsJuegoDe(s, f), (d, sub) => SoloArchivos(d, sub));
            PintarPortadas();
        }

        async Task DetenerPortadas()
        {
            var p = portadas;
            if (p == null || p.Terminado) return;
            p.Cancelar.Cancel();
            X<TextBlock>("TextoPortadas").Text = "Pausando (termino la que va)…";
            try { if (p.Tarea != null) await p.Tarea; } catch { }
            PintarPortadas();
        }

        // Antes de expulsar: si faltan portadas, se pregunta. Devuelve true si se puede expulsar ya.
        async Task<bool> AntesDeExpulsar()
        {
            var p = portadas;
            if (p == null || p.Terminado) return true;
            var r = MessageBox.Show(
                $"Todavía estoy poniendo portadas: van {p.Hechas:N0} de {p.Total:N0} ({p.Falta()}).\n\n" +
                "¿Espero a que terminen y luego expulso la memoria solo?\n\n" +
                "Sí: espero y la expulso al terminar.\nNo: la expulso ya (las que faltan se ponen la próxima vez que la conectes).",
                "MaxiCarga", MessageBoxButton.YesNoCancel, MessageBoxImage.Question);
            if (r == MessageBoxResult.Cancel) return false;
            if (r == MessageBoxResult.Yes)
            {
                expulsarAlTerminar = true;
                X<TextBlock>("TextoPortadasPie").Text = "Expulso la memoria en cuanto terminen las portadas…";
                return false;
            }
            await DetenerPortadas();
            return true;
        }

        // Recuadro bajo la consola: "Actualizando portadas", barra, porcentaje, tiempo y Detener / Seguir / Ocultar
        bool tarjetaOculta;
        void PintarTarjetaPortadas(TrabajoPortadas? p, bool corriendo)
        {
            var tarjeta = X<System.Windows.Controls.Border>("TarjetaPortadas");
            var boton = X<System.Windows.Controls.Button>("BotonDetenerPortadas");
            if (p == null || raiz == null || (p.Terminado && p.Puestas == 0 && !p.Cancelar.IsCancellationRequested)) { tarjeta.Visibility = System.Windows.Visibility.Collapsed; return; }
            if (corriendo) tarjetaOculta = false;
            if (tarjeta.Visibility == System.Windows.Visibility.Collapsed && !corriendo && !p.Cancelar.IsCancellationRequested && tarjetaOculta) return;
            tarjeta.Visibility = System.Windows.Visibility.Visible;
            double pct = p.Total == 0 ? 0 : p.Hechas * 100.0 / p.Total;
            X<System.Windows.Controls.ProgressBar>("BarraPortadasEq").Value = p.Terminado && !p.Cancelar.IsCancellationRequested ? 100 : pct;
            if (corriendo)
            {
                X<TextBlock>("TituloPortadasEq").Text = p.Total == 0 ? "Revisando qué juegos no tienen portada…" : "Actualizando portadas";
                X<TextBlock>("TiempoPortadasEq").Text = p.Total == 0 ? "" : $"{pct:0} %  ·  {p.Falta()}";
                X<TextBlock>("TextoPortadasEq").Text = p.Total == 0 ? "Un momento…" :
                    $"{p.Hechas:N0} de {p.Total:N0} revisadas  ·  {p.Puestas:N0} portadas nuevas" + (p.Consola != "" ? $"  ·  ahora: {p.Consola}" : "") +
                    (expulsarAlTerminar ? "\nAl terminar expulso la memoria sola." : "\nSi la desconectas, la próxima vez sigo donde me quedé.");
                boton.Content = "Detener";
            }
            else if (p.Cancelar.IsCancellationRequested)
            {
                X<TextBlock>("TituloPortadasEq").Text = "Portadas en pausa";
                X<TextBlock>("TiempoPortadasEq").Text = $"{pct:0} %";
                X<TextBlock>("TextoPortadasEq").Text = $"Puse {p.Puestas:N0}. Las que faltan las sigo cuando toques Seguir o la próxima vez que conectes la memoria.";
                boton.Content = "Seguir";
            }
            else
            {
                X<TextBlock>("TituloPortadasEq").Text = "¡Portadas listas!";
                X<TextBlock>("TiempoPortadasEq").Text = "100 %";
                X<TextBlock>("TextoPortadasEq").Text = $"Puse {p.Puestas:N0} portadas nuevas." + (p.Faltaron > 0 ? $" {p.Faltaron:N0} juegos no están en la colección." : "");
                boton.Content = "Ocultar";
            }
        }

        void PintarPortadas()
        {
            var p = portadas;
            var texto = X<TextBlock>("TextoPortadas"); var pie = X<TextBlock>("TextoPortadasPie");
            var barra = X<System.Windows.Controls.ProgressBar>("BarraPortadas"); var boton = X<System.Windows.Controls.Button>("BotonPortadas");
            var botonConsola = X<System.Windows.Controls.Button>("BotonPortadasConsola");
            bool corriendo = p != null && !p.Terminado;
            PintarTarjetaPortadas(p, corriendo);
            boton.Content = corriendo ? "Pausar" : "Buscar portadas";
            boton.IsEnabled = raiz != null && !cargando;
            botonConsola.IsEnabled = raiz != null && !cargando && !corriendo;
            botonConsola.Content = corriendo ? "Buscando portadas…" : "Buscar portadas de esta consola";
            if (p == null)
            {
                barra.Visibility = System.Windows.Visibility.Collapsed;
                texto.Text = raiz == null ? "" : PortadasAuto ? "Las portadas se buscan solas." : "Portadas: en manual.";
                pie.Text = "";
                return;
            }
            barra.Visibility = corriendo && p.Total > 0 ? System.Windows.Visibility.Visible : System.Windows.Visibility.Collapsed;
            barra.Value = p.Total == 0 ? 0 : p.Hechas * 100.0 / p.Total;
            if (corriendo)
            {
                texto.Text = p.Total == 0 ? p.Estado : $"Portadas: {p.Hechas:N0} de {p.Total:N0}  ·  {p.Puestas:N0} puestas  ·  {p.Falta()}" + (p.Consola != "" ? $"\n{p.Estado}: {p.Consola}" : "");
                pie.Text = expulsarAlTerminar ? $"Expulso la memoria al terminar las portadas ({p.Falta()})" : "";
                return;
            }
            // terminó
            texto.Text = p.Total == 0 ? p.Estado : p.Estado + (p.Faltaron > 0 ? $"\n{p.Faltaron:N0} no se encontraron en la colección." : "");
            pie.Text = "";
            if (relojPortadas != null && p.Tag == null)
            {
                p.Tag = "visto";
                if (p.Puestas > 0) _ = ContarJuegos();
                if (expulsarAlTerminar) { expulsarAlTerminar = false; _ = Expulsar(); }
                else if (rehacerPortadas) { rehacerPortadas = false; IniciarPortadas(forzar: true); }
            }
        }
    }
}
