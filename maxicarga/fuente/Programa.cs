// MaxiCarga - carga juegos a la memoria de una consola MaximotOS / ArkOS arrastrándolos.
// Compila con Roslyn contra .NET Framework 4.8 (viene en todo Windows 10/11): ver compilar.ps1
using System;
using System.Collections.Generic;
using System.Collections.ObjectModel;
using System.ComponentModel;
using System.Diagnostics;
using System.IO;
using System.IO.Compression;
using System.Linq;
using System.Reflection;
using System.Threading;
using System.Threading.Tasks;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Markup;
using System.Windows.Media;
using System.Windows.Threading;
using System.Xml;

[assembly: AssemblyTitle("MaxiCarga")]
[assembly: AssemblyProduct("MaxiCarga")]
[assembly: AssemblyDescription("Carga juegos a tu consola MaximotOS")]
[assembly: AssemblyVersion("1.0.0.0")]

namespace MaxiCarga
{
    // ---------------------------------------------------------------- modelo
    public class Sistema
    {
        public string Carpeta { get; set; } = "";
        public string Nombre { get; set; } = "";
        public string NombreSistema { get; set; } = "";   // nombre del sistema en la consola (carpeta del tema)
        public HashSet<string> Exts { get; set; } = new HashSet<string>();
        public string Etiqueta => Nombre + "  (" + Carpeta + ")";
        public override string ToString() => Etiqueta;
    }

    public class Base : INotifyPropertyChanged
    {
        public event PropertyChangedEventHandler? PropertyChanged;
        protected void Avisar(params string[] props) { foreach (var p in props) PropertyChanged?.Invoke(this, new PropertyChangedEventArgs(p)); }
    }

    public enum EstadoCarga { Pendiente, Copiando, Listo, YaEstaba, Error }

    public class ItemCarga : Base
    {
        public string Ruta { get; set; } = "";
        public string Nombre => Path.GetFileName(Ruta);
        public long Tamano { get; set; }
        public List<Sistema> Opciones { get; set; } = new List<Sistema>();
        public string Motivo { get; set; } = "";
        Sistema? sistema;
        public Sistema? Sistema { get => sistema; set { sistema = value; Avisar(nameof(Sistema), nameof(Detalle), nameof(ColorDetalle), nameof(Fondo)); Cambio?.Invoke(); } }
        public Action? Cambio;
        EstadoCarga estado = EstadoCarga.Pendiente;
        public EstadoCarga Estado { get => estado; set { estado = value; Avisar(nameof(Estado), nameof(Detalle), nameof(ColorDetalle), nameof(Fondo), nameof(Editable), nameof(VerProgreso)); } }
        public string Error = "";
        double progreso;
        public double Progreso { get => progreso; set { progreso = value; Avisar(nameof(Progreso)); } }
        public bool Editable => estado == EstadoCarga.Pendiente || estado == EstadoCarga.Error;
        public Visibility VerProgreso => estado == EstadoCarga.Copiando ? Visibility.Visible : Visibility.Collapsed;

        public string Detalle
        {
            get
            {
                string t = Util.Tam(Tamano);
                switch (estado)
                {
                    case EstadoCarga.Copiando: return t + "  ·  cargando...";
                    case EstadoCarga.Listo: return t + "  ·  ¡cargado!";
                    case EstadoCarga.YaEstaba: return t + "  ·  ya estaba en la memoria";
                    case EstadoCarga.Error: return "No se pudo: " + Error;
                }
                if (sistema == null) return t + "  ·  ¿de qué consola es? elígela →";
                return t + "  ·  " + Motivo;
            }
        }
        public Brush ColorDetalle => estado == EstadoCarga.Error ? Util.Pincel("#E3263B")
            : estado == EstadoCarga.Listo || estado == EstadoCarga.YaEstaba ? Util.Pincel("#1F9D5B")
            : sistema == null ? Util.Pincel("#B7791F") : Util.Pincel("#6B6384");
        public Brush Fondo => estado == EstadoCarga.Error ? Util.Pincel("#FDE6E9")
            : estado == EstadoCarga.Listo || estado == EstadoCarga.YaEstaba ? Util.Pincel("#E3F6EA")
            : sistema == null ? Util.Pincel("#FFF4CC") : Util.Pincel("#F4F1FB");
    }

    public class TarjetaConsola
    {
        public Sistema Sistema { get; set; } = new Sistema();
        public string? NombreVisible { get; set; }   // el que le puso el usuario (nombre.xml del tema)
        public string Nombre => NombreVisible ?? Sistema.Nombre;
        public string Carpeta => Sistema.Carpeta;
        public int Cantidad { get; set; }
        public string TextoCantidad => Cantidad == 0 ? "sin juegos" : Cantidad == 1 ? "1 juego" : Cantidad.ToString("N0") + " juegos";
        public Brush Color { get; set; } = Brushes.Gray;
        public int ConPortada { get; set; }
        public string TextoPortadas => Cantidad == 0 || !Portadas.Tiene(Carpeta) && ConPortada == 0 ? "" : ConPortada >= Cantidad ? "todas con portada" : ConPortada == 0 ? "sin portadas aún" : $"{ConPortada:N0} con portada";
        public string? RutaMuestra { get; set; }   // una portada de muestra para la tarjeta
        public ImageSource? Muestra => Util.Miniatura(RutaMuestra, 92);
        public string? RutaFoto { get; set; }      // la foto de la consola en el menú (themes\maximotos\<consola>\system.png)
        public ImageSource? Foto => Util.Miniatura(RutaFoto ?? RutaMuestra, 380);
    }

    public class JuegoEnMemoria
    {
        public string Nombre { get; set; } = "";
        public string Tamano { get; set; } = "";
        public string? RutaPortada { get; set; }
        public ImageSource? Portada => Util.Miniatura(RutaPortada, 88);   // se carga solo cuando se ve en pantalla
        public Visibility SinPortada => RutaPortada == null ? Visibility.Visible : Visibility.Collapsed;
    }

    static class Util
    {
        static readonly Dictionary<string, SolidColorBrush> pinceles = new Dictionary<string, SolidColorBrush>();
        public static SolidColorBrush Pincel(string hex)
        {
            if (!pinceles.TryGetValue(hex, out var p)) { p = new SolidColorBrush((Color)ColorConverter.ConvertFromString(hex)); p.Freeze(); pinceles[hex] = p; }
            return p;
        }
        // Imagen chiquita desde un archivo (no lo deja bloqueado)
        public static ImageSource? Miniatura(string? ruta, int ancho)
        {
            if (ruta == null) return null;
            try
            {
                var b = new System.Windows.Media.Imaging.BitmapImage();
                b.BeginInit();
                b.UriSource = new Uri(ruta);
                b.DecodePixelWidth = ancho;
                b.CacheOption = System.Windows.Media.Imaging.BitmapCacheOption.OnLoad;
                b.CreateOptions = System.Windows.Media.Imaging.BitmapCreateOptions.IgnoreImageCache;
                b.EndInit(); b.Freeze();
                return b;
            }
            catch { return null; }
        }
        public static string Tam(long b)
        {
            if (b >= 1L << 30) return (b / (double)(1L << 30)).ToString("0.0") + " GB";
            if (b >= 1L << 20) return (b / (double)(1L << 20)).ToString("0.0") + " MB";
            return Math.Max(1, b / 1024) + " KB";
        }
        // Tiempo que falta, en palabras ("faltan unos 12 min")
        public static string Falta(long restante, double bytesPorSegundo)
        {
            if (bytesPorSegundo < 1024 || restante <= 0) return "calculando el tiempo…";
            double s = restante / bytesPorSegundo;
            if (s < 60) return "falta menos de 1 min";
            if (s < 3600) return $"faltan unos {Math.Ceiling(s / 60)} min";
            return $"faltan unas {Math.Floor(s / 3600)} h {Math.Ceiling(s % 3600 / 60)} min";
        }
    }

    // ---------------------------------------------------------------- consolas y extensiones
    static class Catalogo
    {
        public static readonly List<Sistema> Sistemas = new List<Sistema>();
        static readonly Dictionary<string, Sistema> porCarpeta = new Dictionary<string, Sistema>(StringComparer.OrdinalIgnoreCase);
        static readonly Dictionary<string, List<Sistema>> porExt = new Dictionary<string, List<Sistema>>();

        // Cuando una terminación la aceptan varias consolas, esta es la que normalmente es.
        static readonly Dictionary<string, string> preferida = new Dictionary<string, string>
        {
            {".gb","gb"},{".dmg","gb"},{".gbc","gbc"},{".gba","gba"},{".nes","nes"},{".fds","fds"},{".unf","famicom"},{".unif","famicom"},
            {".sfc","snes"},{".smc","snes"},{".fig","snes"},{".n64","n64"},{".z64","n64"},{".v64","n64"},{".nds","nds"},
            {".gg","gamegear"},{".sms","mastersystem"},{".md","megadrive"},{".gen","megadrive"},{".smd","megadrive"},{".68k","megadrive"},
            {".32x","sega32x"},{".pce","pcengine"},{".sgx","supergrafx"},{".sg","sg-1000"},{".a26","atari2600"},{".a52","atari5200"},
            {".a78","atari7800"},{".lnx","atarilynx"},{".ngp","ngp"},{".ngc","ngpc"},{".ws","wonderswan"},{".wsc","wonderswancolor"},
            {".vb","virtualboy"},{".pbp","psx"},{".cso","psp"},{".min","pokemonmini"},{".vec","vectrex"},{".col","coleco"},
            {".int","intellivision"},{".d64","c64"},{".tic","tic80"},{".p8","pico-8/carts"},{".jar","j2me"},{".adf","amiga"},
        };
        // Terminaciones que no son juegos: se ignoran al arrastrar.
        public static readonly HashSet<string> NoJuego = new HashSet<string>
        {
            ".txt",".nfo",".diz",".jpg",".jpeg",".gif",".bmp",".url",".ini",".db",".xml",".pdf",".html",".htm",".md5",".sfv",
            ".srm",".sav",".state",".auto",".lnk",".torrent",".dat",".log",".doc",".docx",".rtf",".ds_store"
        };
        // Terminaciones "contenedor": no dicen la consola por sí solas.
        static readonly HashSet<string> Genericas = new HashSet<string> { ".zip", ".7z", ".bin", ".iso", ".cue", ".chd", ".img", ".m3u", ".rar", ".dsk", ".exe", ".sh", ".png" };

        static Catalogo()
        {
            foreach (var f in SistemasDatos.Tabla)
            {
                var s = new Sistema { Carpeta = f[0], Nombre = f[1], NombreSistema = f.Length > 3 ? f[3] : f[0], Exts = new HashSet<string>(f[2].Split(new[] { ' ' }, StringSplitOptions.RemoveEmptyEntries)) };
                Sistemas.Add(s); porCarpeta[s.Carpeta] = s;
                foreach (var e in s.Exts) { if (!porExt.TryGetValue(e, out var l)) porExt[e] = l = new List<Sistema>(); l.Add(s); }
            }
            Sistemas.Sort((a, b) => string.Compare(a.Nombre, b.Nombre, StringComparison.CurrentCultureIgnoreCase));
            var maximoto = new Sistema { Carpeta = "maximotogames", Nombre = "Maximoto Games", NombreSistema = "maximotogames", Exts = new HashSet<string> { ".sh" } };
            Sistemas.Insert(0, maximoto); porCarpeta[maximoto.Carpeta] = maximoto;
        }

        public static Sistema? Por(string carpeta) => porCarpeta.TryGetValue(carpeta, out var s) ? s : null;

        static string Ext(string nombre)
        {
            var n = nombre.ToLowerInvariant();
            if (n.EndsWith(".p8.png")) return ".p8";
            return Path.GetExtension(n);
        }

        // Devuelve la consola si es segura; si no, deja las opciones posibles.
        public static void Clasificar(ItemCarga it)
        {
            string ext = Ext(it.Nombre);
            if (preferida.TryGetValue(ext, out var c) && Por(c) is Sistema p) { it.Opciones = Sistemas; it.Sistema = p; it.Motivo = "va a " + p.Nombre; return; }
            if (!Genericas.Contains(ext) && porExt.TryGetValue(ext, out var l) && l.Count == 1) { it.Opciones = Sistemas; it.Sistema = l[0]; it.Motivo = "va a " + l[0].Nombre; return; }

            if (ext == ".zip")
            {
                try
                {
                    using (var z = ZipFile.OpenRead(it.Ruta))
                    {
                        foreach (var e in z.Entries)
                        {
                            string ie = Ext(e.Name);
                            if (ie == "" || NoJuego.Contains(ie)) continue;
                            if (preferida.TryGetValue(ie, out var c2) && Por(c2) is Sistema p2) { it.Opciones = Sistemas; it.Sistema = p2; it.Motivo = "por lo que trae adentro: " + p2.Nombre; return; }
                            if (!Genericas.Contains(ie) && porExt.TryGetValue(ie, out var l2) && l2.Count == 1) { it.Opciones = Sistemas; it.Sistema = l2[0]; it.Motivo = "por lo que trae adentro: " + l2[0].Nombre; return; }
                        }
                    }
                }
                catch { /* zip dañado o con contraseña: que el usuario elija */ }
            }
            // No se sabe: primero las consolas que aceptan esa terminación, luego todas.
            var posibles = porExt.TryGetValue(ext, out var l3) ? l3.OrderBy(s => s.Nombre).ToList() : new List<Sistema>();
            it.Opciones = posibles.Concat(Sistemas.Where(s => !posibles.Contains(s))).ToList();
            it.Motivo = "";
        }

        public static bool EsJuegoDe(Sistema s, string archivo)
        {
            var n = Path.GetFileName(archivo);
            if (n.StartsWith("Scan_for_new_games", StringComparison.OrdinalIgnoreCase)) return false;
            if (n.Equals("gamelist.xml", StringComparison.OrdinalIgnoreCase)) return false;
            return s.Exts.Contains(Ext(n));
        }
    }

    // ---------------------------------------------------------------- nombres de consola (tema maximotos)
    // Cada consola del tema tiene themes/maximotos/<sistema>/nombre.xml con el nombre que se ve en el menú.
    // Cambiarlo aquí cambia el nombre en la consola la próxima vez que prenda.
    static class Nombres
    {
        public static string? DirTema(string raiz, Sistema s)
        {
            string b = Path.Combine(raiz, "themes", "maximotos");
            foreach (var c in new[] { s.Carpeta.Split('/')[0], s.NombreSistema })
                if (c != "" && Directory.Exists(Path.Combine(b, c))) return Path.Combine(b, c);
            return null;
        }

        public static string? Leer(string raiz, Sistema s)
        {
            try
            {
                string? d = DirTema(raiz, s);
                if (d == null || !File.Exists(Path.Combine(d, "nombre.xml"))) return null;
                var doc = new XmlDocument(); doc.Load(Path.Combine(d, "nombre.xml"));
                string? t = doc.SelectSingleNode("//text[@name='nombre_consola']/text")?.InnerText.Trim();
                return string.IsNullOrEmpty(t) ? null : t;
            }
            catch { return null; }
        }

        public static void Guardar(string raiz, Sistema s, string nombre)
        {
            string d = DirTema(raiz, s) ?? throw new InvalidOperationException("Esta memoria no tiene el tema MaximotOS, así que no se puede cambiar el nombre.");
            string n = System.Security.SecurityElement.Escape(nombre)!;
            string xml = "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n<theme>\n\t<formatVersion>7</formatVersion>\n" +
                         "\t<view name=\"system\">\n\t\t<text name=\"nombre_consola\" extra=\"true\"><text>" + n + "</text></text>\n\t</view>\n" +
                         "\t<view name=\"basic,detailed,video\">\n\t\t<text name=\"nombre_juegos\" extra=\"true\"><text>" + n + "</text></text>\n\t</view>\n</theme>\n";
            string ruta = Path.Combine(d, "nombre.xml");
            File.WriteAllText(ruta + ".maxicarga-tmp", xml, new System.Text.UTF8Encoding(false));
            if (File.Exists(ruta)) File.Delete(ruta);
            File.Move(ruta + ".maxicarga-tmp", ruta);
            // Temas viejos sin el include: se agrega para que la consola lea el nombre.
            string tema = Path.Combine(d, "theme.xml");
            if (File.Exists(tema))
            {
                string t = File.ReadAllText(tema);
                if (!t.Contains("nombre.xml"))
                    File.WriteAllText(tema, t.Replace("</theme>", "\t<include>./nombre.xml</include>\n</theme>"), new System.Text.UTF8Encoding(false));
            }
        }
    }

    // ---------------------------------------------------------------- modelo de la consola
    public class Dato { public string Titulo { get; set; } = ""; public string Valor { get; set; } = ""; }
    public class InfoConsola
    {
        public string Modelo = "Consola";
        public List<Dato> Datos = new List<Dato>();
        public List<string> Avisos = new List<string>();
        public Dictionary<string, object>? Nuevo;   // equipo que no está en la lista: se puede guardar
    }

    // Lista de equipos conocidos: dispositivos.json junto a MaxiCarga.exe (crece con cada equipo nuevo que se conecta).
    static class Equipos
    {
        public static string Ruta => Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "dispositivos.json");
        static List<Dictionary<string, object>>? lista;

        public static List<Dictionary<string, object>> Lista
        {
            get
            {
                if (lista != null) return lista;
                try
                {
                    if (!File.Exists(Ruta))
                        using (var s = Assembly.GetExecutingAssembly().GetManifestResourceStream("MaxiCarga.dispositivos.json")!)
                        using (var o = File.Create(Ruta)) s.CopyTo(o);
                    var js = new System.Web.Script.Serialization.JavaScriptSerializer();
                    lista = js.Deserialize<List<Dictionary<string, object>>>(File.ReadAllText(Ruta));
                }
                catch { lista = new List<Dictionary<string, object>>(); }
                return lista ?? (lista = new List<Dictionary<string, object>>());
            }
        }

        public static string Txt(Dictionary<string, object> e, string k) => e.TryGetValue(k, out var v) && v != null ? (v is System.Collections.ArrayList a ? string.Join(", ", a.Cast<object>()) : v.ToString()!) : "";

        static Dictionary<string, object> Det(Dictionary<string, object> e) => e.TryGetValue("detectar", out var d) && d is Dictionary<string, object> dd ? dd : new Dictionary<string, object>();

        public static Dictionary<string, object>? Buscar(string consola, string dtb, bool esRaspberry, string modeloPi)
        {
            if (esRaspberry)
            {
                foreach (var e in Lista)
                {
                    string r = Txt(Det(e), "raspberry");
                    if (r == "" || r == "*") continue;
                    if (modeloPi != "" && r.Split('|').Any(x => modeloPi.IndexOf(x, StringComparison.OrdinalIgnoreCase) >= 0)) return e;
                }
                return Lista.FirstOrDefault(e => Txt(Det(e), "raspberry") == "*");
            }
            foreach (var e in Lista)
            {
                var d = Det(e);
                if (consola != "" && string.Equals(Txt(d, "console"), consola, StringComparison.OrdinalIgnoreCase)) return e;
                if (dtb != "" && string.Equals(Txt(d, "dtb"), dtb, StringComparison.OrdinalIgnoreCase)) return e;
            }
            return null;
        }

        public static void Agregar(Dictionary<string, object> e)
        {
            Lista.Add(e);
            var js = new System.Web.Script.Serialization.JavaScriptSerializer();
            // una línea por equipo: se puede leer y editar a mano
            string texto = "[\n" + string.Join(",\n", Lista.Select(x => "  " + js.Serialize(x))) + "\n]\n";
            File.WriteAllText(Ruta + ".tmp", texto, new System.Text.UTF8Encoding(false));
            if (File.Exists(Ruta)) File.Copy(Ruta, Ruta + ".anterior", true);
            File.Copy(Ruta + ".tmp", Ruta, true); File.Delete(Ruta + ".tmp");
        }
    }

    static class Detector
    {
        static string Leer(string ruta) { try { return File.Exists(ruta) ? File.ReadAllText(ruta) : ""; } catch { return ""; } }

        public static bool EsRaspberry(string r) =>
            File.Exists(Path.Combine(r, "config.txt")) && (File.Exists(Path.Combine(r, "start4.elf")) || File.Exists(Path.Combine(r, "start.elf")) ||
            File.Exists(Path.Combine(r, "kernel8.img")) || File.Exists(Path.Combine(r, "kernel_2712.img")) || File.Exists(Path.Combine(r, "bootcode.bin")));

        // Parte de arranque de la memoria: BOOT de ArkOS (boot.ini) o de Raspberry (config.txt)
        public static string? BuscarArranque()
        {
            try
            {
                foreach (var d in DriveInfo.GetDrives())
                {
                    try
                    {
                        if (!d.IsReady || d.DriveType == DriveType.Network) continue;
                        string r = d.RootDirectory.FullName;
                        if (File.Exists(Path.Combine(r, "boot.ini")) && (File.Exists(Path.Combine(r, ".console")) || Directory.Exists(Path.Combine(r, "consoles")) || Leer(Path.Combine(r, "boot.ini")).Contains("rk3326")))
                            return r;
                        if (EsRaspberry(r)) return r;
                    }
                    catch { }
                }
            }
            catch { }
            return null;
        }

        // Ficha que escribe MaximotOS en la memoria la primera vez que prende en un equipo (modelo=..., ram_mb=..., pantalla=...)
        static Dictionary<string, string> Ficha(string? arranque)
        {
            var f = new Dictionary<string, string>();
            if (arranque == null) return f;
            foreach (var l in Leer(Path.Combine(arranque, "maximot-equipo.txt")).Split('\n'))
            {
                int k = l.IndexOf('=');
                if (k > 0) f[l.Substring(0, k).Trim()] = l.Substring(k + 1).Trim();
            }
            return f;
        }

        public static InfoConsola Detectar(string? roms, string? arranque)
        {
            var info = new InfoConsola();
            void D(string t, string v) { if (!string.IsNullOrWhiteSpace(v) && !info.Datos.Any(x => x.Titulo == t)) info.Datos.Add(new Dato { Titulo = t, Valor = v }); }

            string id = "", dtb = "", pantalla = "", palancas = "", chip = "", cpu = "";
            bool rpi = arranque != null && EsRaspberry(arranque);
            var ficha = Ficha(arranque);
            ficha.TryGetValue("modelo", out var modeloPi);
            modeloPi ??= "";

            if (arranque != null && !rpi)
            {
                id = Leer(Path.Combine(arranque, ".console")).Trim();
                string boot = Leer(Path.Combine(arranque, "boot.ini"));
                var m = System.Text.RegularExpressions.Regex.Match(boot, @"load mmc \S+ \$\{dtb_loadaddr\} (rk\d+)-(\S+?)-linux\.dtb");
                if (m.Success) { chip = m.Groups[1].Value.ToUpperInvariant(); dtb = m.Groups[2].Value; }
                var f = System.Text.RegularExpressions.Regex.Match(boot, @"max_cpufreq=(\d+)");
                if (f.Success) cpu = (int.Parse(f.Groups[1].Value) / 1000.0).ToString("0.0#") + " GHz";
                var c = System.Text.RegularExpressions.Regex.Match(Leer(Path.Combine(arranque, "clone_log.txt")), @"Device:\s*([\w\-]+),\s*(\d+x\d+),\s*joy=(\d)");
                if (c.Success) { if (id == "") id = c.Groups[1].Value; pantalla = c.Groups[2].Value.Replace("x", " × "); palancas = c.Groups[3].Value; }
            }

            var e = Equipos.Buscar(id, dtb, rpi, modeloPi);
            if (e != null)
            {
                info.Modelo = Equipos.Txt(e, "nombre");
                // lo que se midió en el equipo manda; lo de la lista completa
                if (pantalla != "") D("Pantalla", pantalla + (pantalla == "720 × 720" ? " (cuadrada)" : ""));
                if (chip != "") D("Procesador", (chip == "RK3326" ? "RK3326 · 4 núcleos" : chip) + (cpu != "" ? " · " + cpu : ""));
                D("Procesador", Equipos.Txt(e, "procesador"));
                if (ficha.TryGetValue("ram_mb", out var rm) && int.TryParse(rm, out var rmb)) D("RAM", rmb > 1500 ? Math.Round(rmb / 1024.0) + " GB" : rmb + " MB");
                D("Pantalla", ficha.TryGetValue("pantalla", out var fp) ? fp : Equipos.Txt(e, "pantalla"));
                D("Salida a TV", Equipos.Txt(e, "salida_tv") == "no" ? "" : Equipos.Txt(e, "salida_tv"));
                if (palancas != "") D("Palancas", palancas);
                if (Equipos.Txt(e, "resoluciones").Contains("auto")) D("Resoluciones", "Automática, HD, Full HD" + (Equipos.Txt(e, "resoluciones").Contains("3840") ? ", 4K" : ""));
                D("Base", Equipos.Txt(e, "sistema_base"));
                if (rpi && modeloPi == "") info.Avisos.Add("Es una Raspberry. El modelo exacto lo sabré cuando MaximotOS prenda una vez en ella.");
            }
            else if (arranque != null)
            {
                info.Modelo = "Equipo nuevo" + (id != "" ? " (" + id + ")" : dtb != "" ? " (" + dtb + ")" : "");
                info.Nuevo = new Dictionary<string, object>
                {
                    ["id"] = id != "" ? id : dtb != "" ? dtb : "nuevo-" + DateTime.Now.ToString("yyyyMMddHHmm"),
                    ["nombre"] = id != "" ? id.ToUpperInvariant() : "Equipo nuevo",
                    ["detectar"] = rpi ? new Dictionary<string, object> { ["raspberry"] = modeloPi != "" ? modeloPi : "*" }
                                       : new Dictionary<string, object> { ["console"] = id, ["dtb"] = dtb },
                    ["familia"] = rpi ? "raspberry" : chip.ToLowerInvariant(),
                    ["procesador"] = chip + (cpu != "" ? " · " + cpu : ""),
                    ["pantalla"] = pantalla,
                    ["visto"] = DateTime.Now.ToString("yyyy-MM-dd") + " · detectado por MaxiCarga",
                    ["notas"] = "Pendiente de revisar con fotos o número de serie.",
                };
                if (chip != "") D("Procesador", chip + (cpu != "" ? " · " + cpu : ""));
                if (pantalla != "") D("Pantalla", pantalla);
                if (palancas != "") D("Palancas", palancas);
                info.Avisos.Add("No lo tengo en mi lista. Guárdalo y luego lo completamos con fotos o su número de serie.");
            }
            else info.Avisos.Add("No veo la parte de arranque de la memoria (BOOT); no puedo saber el modelo.");
            if (id != "") D("Placa", id);

            if (roms != null)
            {
                string logs = Path.Combine(roms, "maximot-logs");
                var mem = System.Text.RegularExpressions.Regex.Match(Leer(Path.Combine(logs, "informe-sistema.txt")), @"Mem:\s+(\d+)");
                if (mem.Success) { int mb = int.Parse(mem.Groups[1].Value); D("RAM", mb > 1500 ? Math.Round(mb / 1024.0) + " GB" : "1 GB"); }
                if (e != null) D("RAM", Equipos.Txt(e, "ram"));
                try { D("Memoria", Util.Tam(new DriveInfo(roms).TotalSize)); } catch { }
                D("Sistema", Directory.Exists(Path.Combine(roms, "themes", "maximotos")) ? "MaximotOS" : "otro");

                string inst = Leer(Path.Combine(logs, "instalacion.txt"));
                D("Protección", inst.Contains("activando proteccion") ? "activa" : "no instalada");
                if (!inst.Contains("activando proteccion")) info.Avisos.Add("Falta activar la protección: en la consola, Tools → MaximotOS - Activar proteccion.");

                int maxT = 0; string proc = "";
                foreach (var arch in new[] { "registro-anterior.txt", "registro-actual.txt" })
                    foreach (System.Text.RegularExpressions.Match t in System.Text.RegularExpressions.Regex.Matches(Leer(Path.Combine(logs, arch)), @"temp=(\d+)C.*?proceso=(\S+)"))
                    {
                        int v = int.Parse(t.Groups[1].Value);
                        if (v > maxT) { maxT = v; proc = t.Groups[2].Value; }
                    }
                if (maxT > 0)
                {
                    D("Temp. máxima", maxT + " °C");
                    if (maxT >= 80) info.Avisos.Add($"Se calentó mucho ({maxT} °C) jugando con {proc}. Déjala descansar y no la tapes.");
                    else if (maxT >= 70) info.Avisos.Add($"Llegó a {maxT} °C con {proc}: está bien, pero vigílala.");
                }
                string kernel = Leer(Path.Combine(logs, "kernel-anterior.txt")) + Leer(Path.Combine(logs, "kernel-actual.txt"));
                if (System.Text.RegularExpressions.Regex.IsMatch(kernel, @"Kernel panic|Out of memory|oom-kill|I/O error", System.Text.RegularExpressions.RegexOptions.IgnoreCase))
                    info.Avisos.Add("El registro tiene errores del sistema (memoria llena o fallas de lectura). Pídeme que lo revise.");
                if (info.Avisos.Count == 0 && maxT > 0) info.Avisos.Add("✓ Todo bien en el último registro.");
            }
            return info;
        }
    }

    // ---------------------------------------------------------------- huella
    // Identificador único de cada equipo con MaximotOS: /roms/maximot-data/huella.json.
    // Sirve para saber qué actualizaciones le tocan (solo mejoras y firmware, nunca juegos). Sin datos personales.
    static class Huella
    {
        public const string VersionMaximotOS = "0.1";
        static string Registro => Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "equipos-registrados.json");

        public static Dictionary<string, object>? Leer(string roms)
        {
            try
            {
                string f = Path.Combine(roms, "maximot-data", "huella.json");
                if (!File.Exists(f)) return null;
                return new System.Web.Script.Serialization.JavaScriptSerializer().Deserialize<Dictionary<string, object>>(File.ReadAllText(f));
            }
            catch { return null; }
        }

        // Crea la huella si el equipo tiene MaximotOS y aún no la tiene. Nunca cambia una que ya existe.
        public static string? Asegurar(string roms, InfoConsola info)
        {
            try
            {
                if (!Directory.Exists(Path.Combine(roms, "themes", "maximotos"))) return null;
                var js = new System.Web.Script.Serialization.JavaScriptSerializer();
                var d = Leer(roms);
                if (d == null || !d.ContainsKey("id"))
                {
                    string g = Guid.NewGuid().ToString("N").ToUpperInvariant();
                    d = new Dictionary<string, object>
                    {
                        ["id"] = $"MXM-{g.Substring(0, 4)}-{g.Substring(4, 4)}-{g.Substring(8, 4)}-{g.Substring(12, 4)}",
                        ["creada"] = DateTime.Now.ToString("s"),
                        ["modelo"] = info.Modelo,
                        ["placa"] = info.Datos.FirstOrDefault(x => x.Titulo == "Placa")?.Valor ?? "",
                        ["sistema"] = "MaximotOS",
                        ["version"] = VersionMaximotOS,
                        ["canal"] = "estable",
                        ["nota"] = "Identifica este equipo para recibir actualizaciones de MaximotOS (mejoras y firmware, nunca juegos). No contiene datos personales.",
                    };
                    string dir = Path.Combine(roms, "maximot-data");
                    Directory.CreateDirectory(dir);
                    string f = Path.Combine(dir, "huella.json");
                    File.WriteAllText(f + ".tmp", js.Serialize(d), new System.Text.UTF8Encoding(false));
                    File.Copy(f + ".tmp", f, true);
                    File.Delete(f + ".tmp");
                }
                Registrar(d, info, js);
                return d["id"].ToString();
            }
            catch { return null; }
        }

        // Lista local (junto a MaxiCarga) de los equipos que se han conectado, por huella.
        static void Registrar(Dictionary<string, object> h, InfoConsola info, System.Web.Script.Serialization.JavaScriptSerializer js)
        {
            var reg = new Dictionary<string, object>();
            try { if (File.Exists(Registro)) reg = js.Deserialize<Dictionary<string, object>>(File.ReadAllText(Registro)) ?? reg; } catch { }
            string id = h["id"].ToString()!;
            var e = reg.TryGetValue(id, out var v) && v is Dictionary<string, object> ve ? ve : new Dictionary<string, object> { ["primera_vez"] = DateTime.Now.ToString("s") };
            e["modelo"] = info.Modelo;
            e["version"] = h.TryGetValue("version", out var ver) ? ver : "";
            e["ultima_vez"] = DateTime.Now.ToString("s");
            reg[id] = e;
            File.WriteAllText(Registro, js.Serialize(reg), new System.Text.UTF8Encoding(false));
        }
    }

    // ---------------------------------------------------------------- consola por cable (PRUEBA)
    // Con la herramienta "MaximotOS - Probar conexion con PC", la consola se presenta por USB tipo C como
    // red por cable (USB 1D6B:0104, serie = huella) y responde en 169.254.77.2:8777 con su huella.
    static class Cable
    {
        public const string Ip = "169.254.77.2";
        public class Estado { public string Usb = ""; public string Red = ""; public Dictionary<string, object>? Huella; public string Error = ""; }

        public static Estado Revisar()
        {
            var e = new Estado();
            try
            {
                using (var q = new System.Management.ManagementObjectSearcher(
                    "SELECT Name, DeviceID, Status FROM Win32_PnPEntity WHERE DeviceID LIKE '%VID_1D6B&PID_0104%' OR DeviceID LIKE '%VID_2207%'"))
                    foreach (System.Management.ManagementObject m in q.Get())
                        e.Usb += $"{m["Name"]} [{m["Status"]}] {m["DeviceID"]}\n";
                using (var q = new System.Management.ManagementObjectSearcher(
                    "SELECT Name, NetConnectionStatus FROM Win32_NetworkAdapter WHERE Name LIKE '%NCM%' OR Name LIKE '%NDIS%' OR Name LIKE '%CDC%'"))
                    foreach (System.Management.ManagementObject m in q.Get())
                        e.Red += $"{m["Name"]} (estado {m["NetConnectionStatus"]})\n";
            }
            catch (Exception ex) { e.Error = ex.Message; }
            if (e.Usb == "" && e.Red == "") return e;
            // 169.254.77.2 sin internet compartido; 192.168.137.250 cuando Windows comparte internet
            foreach (var ip in new[] { IpActual, Ip, IpCompartida })
            {
                try
                {
                    e.Huella = new System.Web.Script.Serialization.JavaScriptSerializer().Deserialize<Dictionary<string, object>>(Pedir(ip, "/huella.json"));
                    IpActual = ip; e.Error = ""; UltimaHuella = e.Huella; break;
                }
                catch (Exception ex) { e.Error = ex.Message; }
            }
            return e;
        }
        public const string IpCompartida = "192.168.137.250";
        static string IpActual = Ip;
        public static Dictionary<string, object>? UltimaHuella;
        public static string[] Ips() => new[] { IpActual, Ip, IpCompartida }.Distinct().ToArray();
        static string Pedir(string ip, string ruta)
        {
            var req = (System.Net.HttpWebRequest)System.Net.WebRequest.Create($"http://{ip}:8777{ruta}");
            req.Timeout = 1500; req.ReadWriteTimeout = 1500; req.Proxy = null;
            using (var r = req.GetResponse())
            using (var s = new StreamReader(r.GetResponseStream()!))
                return s.ReadToEnd();
        }
        // La consola se pausa y presenta su memoria EASYROMS a Windows (Modo PC)
        public static bool PedirModoPc()
        {
            foreach (var ip in new[] { IpActual, Ip, IpCompartida })
                try { Pedir(ip, "/modo-pc"); return true; } catch { }
            return false;
        }

        public static string Texto(Estado e)
        {
            if (e.Huella != null)
                return $"Consola conectada por cable: {(e.Huella.TryGetValue("modelo", out var mo) ? mo : "MaximotOS")} · huella {(e.Huella.TryGetValue("id", out var id) ? id : "?")}\n" +
                       "Puedes abrir su memoria sin sacarla o compartirle internet para jugar en línea.";
            if (e.Usb.Contains("VID_2207"))
                return "Hay un aparato Rockchip conectado por USB en modo de grabación (no es una red).";
            if (e.Usb != "" || e.Red != "")
                return "Se detectó una consola MaximotOS por el cable. Esperando a que responda…";
            return "";
        }
    }

    // ---------------------------------------------------------------- reporte para Claude
    // Cada vez que se conecta una memoria, MaxiCarga escribe un reporte de texto en "reportes\" (junto al .exe).
    // Claude lo lee para saber qué equipo es y adaptar MaximotOS. No sale de la computadora: solo se escribe aquí.
    static class Reporte
    {
        public static string Carpeta => Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "reportes");
        static readonly string[] textos = { ".txt", ".ini", ".cfg", ".conf", ".json", ".log", ".cmd", "" };

        public static string Escribir(string? roms, string? arranque)
        {
            var sb = new System.Text.StringBuilder();
            void L(string s = "") => sb.AppendLine(s);
            L("REPORTE MAXICARGA  " + DateTime.Now.ToString("yyyy-MM-dd HH:mm:ss"));
            L("Para: Claude. Sirve para reconocer el equipo y adaptarle MaximotOS.");
            L();
            var info = Detector.Detectar(roms, arranque);
            L("== EQUIPO DETECTADO");
            L("modelo: " + info.Modelo + (info.Nuevo != null ? "   (NUEVO: no está en dispositivos.json)" : ""));
            foreach (var d in info.Datos) L($"{d.Titulo}: {d.Valor}");
            foreach (var a in info.Avisos) L("aviso: " + a);
            var hu = roms != null ? Huella.Leer(roms) : null;
            L("huella: " + (hu != null ? string.Join("  ", hu.Where(k => k.Key != "nota").Select(k => k.Key + "=" + k.Value)) : "(no tiene)"));
            L();

            L("== UNIDADES EN ESTA PC");
            foreach (var d in DriveInfo.GetDrives())
            {
                try
                {
                    if (!d.IsReady) { L($"{d.Name} {d.DriveType} (no lista)"); continue; }
                    L($"{d.Name} {d.DriveType}  etiqueta='{d.VolumeLabel}'  formato={d.DriveFormat}  total={Util.Tam(d.TotalSize)}  libre={Util.Tam(d.AvailableFreeSpace)}");
                }
                catch (Exception ex) { L($"{d.Name} error: {ex.Message}"); }
            }
            try
            {
                using (var q = new System.Management.ManagementObjectSearcher("SELECT Model, InterfaceType, MediaType, Size, PNPDeviceID FROM Win32_DiskDrive"))
                    foreach (System.Management.ManagementObject m in q.Get())
                        L($"disco: {m["Model"]}  interfaz={m["InterfaceType"]}  tipo={m["MediaType"]}  tamaño={Util.Tam(Convert.ToInt64(m["Size"] ?? 0L))}  id={m["PNPDeviceID"]}");
            }
            catch (Exception ex) { L("discos: " + ex.Message); }
            L();

            if (arranque != null)
            {
                L("== ARRANQUE (" + arranque + ")" + (Detector.EsRaspberry(arranque) ? "  tipo Raspberry" : ""));
                Listar(sb, arranque, 2);
                foreach (var f in Directory.GetFiles(arranque))
                {
                    var fi = new FileInfo(f);
                    string ext = fi.Extension.ToLowerInvariant();
                    if (fi.Length > 0 && fi.Length < 40_000 && textos.Contains(ext) && !fi.Name.StartsWith("."))
                    {
                        L(); L("---- " + fi.Name);
                        try { L(File.ReadAllText(f).TrimEnd()); } catch { }
                    }
                }
                string con = Path.Combine(arranque, ".console");
                if (File.Exists(con)) { L(); L("---- .console"); L(File.ReadAllText(con).Trim()); }
                L();
            }

            if (roms != null)
            {
                L("== JUEGOS (" + roms + ")");
                Listar(sb, roms, 1);
                string logs = Path.Combine(roms, "maximot-logs");
                if (Directory.Exists(logs))
                    foreach (var f in Directory.GetFiles(logs, "*.txt"))
                    {
                        L(); L("---- maximot-logs/" + Path.GetFileName(f));
                        try
                        {
                            var lineas = File.ReadAllLines(f);
                            foreach (var l in lineas.Skip(Math.Max(0, lineas.Length - 120))) L(l);
                        }
                        catch { }
                    }
            }

            Directory.CreateDirectory(Carpeta);
            string id = (info.Nuevo != null ? "nuevo-" : "") + new string(info.Modelo.Where(ch => char.IsLetterOrDigit(ch) || ch == ' ').ToArray()).Trim().Replace(' ', '-');
            string ruta = Path.Combine(Carpeta, DateTime.Now.ToString("yyyy-MM-dd_HHmmss") + "_" + id + ".txt");
            File.WriteAllText(ruta, sb.ToString(), new System.Text.UTF8Encoding(false));
            File.WriteAllText(Path.Combine(Carpeta, "ULTIMO.txt"), sb.ToString(), new System.Text.UTF8Encoding(false));
            return ruta;
        }

        static void Listar(System.Text.StringBuilder sb, string dir, int niveles, string sangria = "")
        {
            try
            {
                foreach (var d in Directory.GetDirectories(dir).OrderBy(x => x))
                {
                    var n = Path.GetFileName(d);
                    if (n == "System Volume Information") continue;
                    int cuantos = 0; try { cuantos = Directory.GetFileSystemEntries(d).Length; } catch { }
                    sb.AppendLine($"{sangria}[{n}]  ({cuantos})");
                    if (niveles > 1) Listar(sb, d, niveles - 1, sangria + "    ");
                }
                foreach (var f in Directory.GetFiles(dir).OrderBy(x => x))
                {
                    long l = 0; try { l = new FileInfo(f).Length; } catch { }
                    sb.AppendLine($"{sangria}{Path.GetFileName(f)}  {Util.Tam(l)}");
                }
            }
            catch (Exception ex) { sb.AppendLine(sangria + "(no se pudo leer: " + ex.Message + ")"); }
        }
    }

    // ---------------------------------------------------------------- ventana
    public class App : Application
    {
        [STAThread]
        public static void Main(string[] args)
        {
            // Parte de administrador (leer o grabar el disco completo): sin ventana
            if (args.Length == 5 && args[0] == "--elevado" && args[1] == "salud") { Environment.Exit(Salud.Elevado(args)); return; }
            if (args.Length >= 2 && args[0] == "--enviar") { Environment.Exit(Actualizar.Linea(args)); return; }
            if (args.Length >= 1 && args[0] == "--clave-publica") { Clave.Publicar(); File.WriteAllText(Path.Combine(Path.GetTempPath(), "maxicarga-clave.json"), Clave.PublicaJson()); Environment.Exit(0); return; }
            if (args.Length >= 6 && args[0] == "--elevado") { Environment.Exit(Elevado.Correr(args)); return; }
            // Prueba: arma el paquete de instalación en una carpeta cualquiera (no toca ninguna memoria)
            if (args.Length == 2 && args[0] == "--probar-paquete")
            {
                var sh = File.ReadAllText(Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "paquete", "instalar-maximotos.sh")).Replace("\r\n", "\n");
                Tar.Escribir(args[1], new[] { ("VERSION", System.Text.Encoding.ASCII.GetBytes("MaximotOS prueba\n")), ("install.sh", new System.Text.UTF8Encoding(false).GetBytes(sh)), ("CHUNKS", new byte[0]), ("META", System.Text.Encoding.ASCII.GetBytes("maximotos\n")) });
                return;
            }
            // Prueba: pone portadas en una carpeta de prueba (args[1] = carpeta que hace de memoria) y escribe el resultado
            if (args.Length == 2 && args[0] == "--probar-portadas")
            {
                var t = new TrabajoPortadas();
                t.Iniciar(args[1], Catalogo.Sistemas, (s, f) => Catalogo.EsJuegoDe(s, f), (d, sub) => Principal.Archivos(d, sub));
                t.Tarea!.Wait();
                File.WriteAllText(Path.Combine(args[1], "resultado-portadas.txt"), $"total={t.Total} puestas={t.Puestas} faltaron={t.Faltaron}\r\n{t.Estado}\r\n");
                return;
            }
            // Prueba: arma la foto de consola (640x480) desde una imagen, sin tocar ninguna memoria
            if (args.Length == 3 && args[0] == "--probar-foto") { Principal.ProbarFoto(args[1], args[2]); return; }
            Principal.SinPortadas = args.Contains("--sin-portadas");
            var app = new App();
            app.DispatcherUnhandledException += (s, e) =>
            {
                MessageBox.Show("Algo salió mal:\n\n" + e.Exception.Message, "MaxiCarga", MessageBoxButton.OK, MessageBoxImage.Warning);
                e.Handled = true;
            };
            app.Run(new Principal().Ventana);
        }
    }

    public partial class Principal
    {
        public readonly Window Ventana;
        readonly ObservableCollection<ItemCarga> cola = new ObservableCollection<ItemCarga>();
        readonly ObservableCollection<TarjetaConsola> tarjetas = new ObservableCollection<TarjetaConsola>();
        List<TarjetaConsola> todasLasTarjetas = new List<TarjetaConsola>();
        List<JuegoEnMemoria> juegosAbiertos = new List<JuegoEnMemoria>();
        TarjetaConsola? consolaAbierta;
        string? raiz;            // ej. F:\
        bool cargando, expulsando;
        CancellationTokenSource? cancelarConteo;
        string claveReporte = "";

        T X<T>(string nombre) where T : class => (T)Ventana.FindName(nombre);

        static readonly string[] coloresTarjeta = { "#5B3FD9", "#E3263B", "#1F9D5B", "#F08A24", "#2B7BD8", "#C2378F", "#0E9AA7", "#8A5CF6" };

        public Principal()
        {
            using (var s = Assembly.GetExecutingAssembly().GetManifestResourceStream("MaxiCarga.Ventana.xaml")!)
                Ventana = (Window)XamlReader.Load(s);
            try { Ventana.Icon = System.Windows.Media.Imaging.BitmapFrame.Create(Assembly.GetExecutingAssembly().GetManifestResourceStream("MaxiCarga.icono.ico")!); } catch { }

            X<ListBox>("ListaCarga").ItemsSource = cola;
            X<ItemsControl>("ListaConsolas").ItemsSource = tarjetas;
            X<ComboBox>("ComboTodos").ItemsSource = Catalogo.Sistemas;
            cola.CollectionChanged += (s, e) => Refrescar();

            // Arrastrar: a toda la ventana, pero se ilumina la zona
            Ventana.DragEnter += (s, e) => Iluminar(e, true);
            Ventana.DragOver += (s, e) => Iluminar(e, true);
            Ventana.DragLeave += (s, e) => Iluminar(e, false);
            Ventana.Drop += (s, e) =>
            {
                Iluminar(e, false);
                if (e.Data.GetData(DataFormats.FileDrop) is string[] rutas) { if (raiz != null && paso < 0) Vista("juegos"); Agregar(rutas); }
            };
            X<Grid>("ZonaArrastre").MouseLeftButtonUp += (s, e) => ElegirArchivos();

            // Botones dentro de plantillas (quitar fila / abrir consola)
            Ventana.AddHandler(Button.ClickEvent, new RoutedEventHandler(ClicGeneral));

            X<Button>("BotonCargar").Click += async (s, e) => await Cargar();
            X<Button>("BotonLimpiar").Click += (s, e) =>
            {
                foreach (var it in cola.Where(i => i.Estado != EstadoCarga.Copiando).ToList()) cola.Remove(it);
            };
            X<Button>("BotonPonerATodos").Click += (s, e) =>
            {
                if (X<ComboBox>("ComboTodos").SelectedItem is Sistema sis)
                    foreach (var it in cola.Where(i => i.Sistema == null && i.Editable)) { it.Sistema = sis; it.Motivo = "elegido por ti"; }
            };
            X<Button>("BotonExpulsar").Click += async (s, e) => await Expulsar();
            X<CheckBox>("VerTodas").Click += (s, e) => FiltrarTarjetas();
            X<Button>("BotonCerrarJuegos").Click += (s, e) => X<Grid>("PanelJuegos").Visibility = Visibility.Collapsed;
            X<Button>("BotonAbrirCarpeta").Click += (s, e) =>
            {
                if (raiz != null && consolaAbierta != null)
                    Process.Start("explorer.exe", "\"" + Path.Combine(raiz, consolaAbierta.Carpeta.Replace('/', '\\')) + "\"");
            };
            X<TextBox>("BuscarJuego").TextChanged += (s, e) => FiltrarJuegos();
            X<Button>("BotonGuardarEquipo").Click += (s, e) => GuardarEquipo();
            IniciarRespaldo();
            IniciarAsistente();
            IniciarPortadasUI();
            IniciarFotos(); IniciarSalud();
            // Consola por cable: abrir su memoria (la consola se pausa) o compartirle internet
            X<Button>("BotonModoPc").Click += (s, e) =>
            {
                X<Button>("BotonModoPc").IsEnabled = false;
                X<TextBlock>("TextoAviso").Text = "Abriendo la memoria de la consola por el cable…";
                // Este kernel no trae "memoria USB": se abre por la red del cable (Cable.PedirModoPc queda para consolas que sí la traigan)
                Task.Run(() => { try { return MemoriaRed.Abrir(); } catch (Exception ex) { return ((string?)null, ex.Message); } }).ContinueWith(t =>
                {
                    X<Button>("BotonModoPc").IsEnabled = true;
                    if (t.Result.Item1 == null) X<TextBlock>("TextoAviso").Text = "No pude abrir la memoria por el cable: " + t.Result.Item2;
                    else BuscarMemoria();
                }, TaskScheduler.FromCurrentSynchronizationContext());
            };
            X<Button>("BotonCompartirArriba").Click += (s, e) => X<Button>("BotonCompartir").RaiseEvent(new RoutedEventArgs(System.Windows.Controls.Primitives.ButtonBase.ClickEvent));
            X<Button>("BotonCompartir").Click += (s, e) =>
            {
                string exe = Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "Compartir internet con mi consola.exe");
                try { Process.Start(new ProcessStartInfo(exe, "--activar") { Verb = "runas", UseShellExecute = true }); }
                catch { /* canceló el permiso de administrador */ }
            };
            X<Button>("BotonReportes").Click += (s, e) => { Directory.CreateDirectory(Reporte.Carpeta); Process.Start("explorer.exe", "\"" + Reporte.Carpeta + "\""); };
            X<Button>("BotonRenombrar").Click += (s, e) => ModoEditar(true);
            X<Button>("BotonCancelarNombre").Click += (s, e) => ModoEditar(false);
            X<Button>("BotonGuardarNombre").Click += (s, e) => GuardarNombre();
            X<TextBox>("EditarNombre").KeyDown += (s, e) =>
            {
                if (e.Key == Key.Enter) { GuardarNombre(); e.Handled = true; }
                else if (e.Key == Key.Escape) { ModoEditar(false); e.Handled = true; }
            };
            Ventana.KeyDown += (s, e) => { if (e.Key == Key.Escape) X<Grid>("PanelJuegos").Visibility = Visibility.Collapsed; };
            Ventana.Closing += (s, e) =>
            {
                if (cargando && MessageBox.Show("Todavía estoy cargando juegos. Si cierras ahora, el juego que se está copiando no quedará.\n\n¿Cerrar de todos modos?",
                    "MaxiCarga", MessageBoxButton.YesNo, MessageBoxImage.Warning) != MessageBoxResult.Yes) e.Cancel = true;
            };

            var reloj = new DispatcherTimer { Interval = TimeSpan.FromSeconds(1.5) };
            reloj.Tick += (s, e) => BuscarMemoria();
            // Se empieza cuando la ventana ya está abierta: así lo que se hace en segundo plano regresa a la ventana.
            Ventana.Loaded += (s, e) => { reloj.Start(); BuscarMemoria(); };
            var relojCable = new DispatcherTimer { Interval = TimeSpan.FromSeconds(3) };
            relojCable.Tick += (s, e) => RevisarCable();
            Ventana.Loaded += (s, e) => relojCable.Start();
            Refrescar();
        }

        // ------------------------------------------------ memoria
        static bool PareceConsola(DriveInfo d)
        {
            try
            {
                if (!d.IsReady) return false;
                if (string.Equals(d.VolumeLabel, "EASYROMS", StringComparison.OrdinalIgnoreCase)) return true;
                string r = d.RootDirectory.FullName;
                return Directory.Exists(Path.Combine(r, "themes")) && (Directory.Exists(Path.Combine(r, "gba")) || Directory.Exists(Path.Combine(r, "snes")) || Directory.Exists(Path.Combine(r, "nes")));
            }
            catch { return false; }
        }

        void BuscarMemoria()
        {
            if (expulsando) return;
            DriveInfo? d = null;
            try { d = DriveInfo.GetDrives().FirstOrDefault(x => (x.DriveType != DriveType.Network || MemoriaRed.EsRed(x.Name)) && PareceConsola(x)); } catch { }
            string? nueva = d?.RootDirectory.FullName;
            // Reporte para Claude: uno cada vez que cambia lo conectado (memoria de juegos o parte de arranque)
            string? arranque = Detector.BuscarArranque();
            string clave = (nueva ?? "-") + "|" + (arranque ?? "-");
            if (clave != claveReporte)
            {
                claveReporte = clave;
                if (nueva != null || arranque != null)
                {
                    string? n2 = nueva, a2 = arranque;
                    Task.Run(() => { try { return Reporte.Escribir(n2, a2); } catch (Exception ex) { return "error: " + ex.Message; } })
                        .ContinueWith(t => X<TextBlock>("TextoReporte").Text = t.Result.StartsWith("error")
                            ? "No pude guardar el reporte (" + t.Result + ")"
                            : "Reporte para Claude guardado: " + Path.GetFileName(t.Result), TaskScheduler.FromCurrentSynchronizationContext());
                }
                if (nueva == raiz && raiz == null)
                    X<TextBlock>("TextoAviso").Text = TextoEquipoSinJuegos() ?? "Mete la microSD en la computadora, o conecta la consola con su cable USB-C. La busco sola, no tienes que hacer nada más.";
            }
            if (nueva == raiz) { if (d != null) MostrarEspacio(d); return; }
            if (nueva == null && cargando) return; // se cayó durante la carga: lo maneja Cargar()
            raiz = nueva;
            var aviso = X<Border>("Aviso");
            if (raiz == null)
            {
                X<TextBlock>("IconoAviso").Text = "\uE88E";
                X<TextBlock>("TituloAviso").Text = "Conecta la memoria o tu consola";
                X<TextBlock>("TextoAviso").Text = TextoEquipoSinJuegos() ?? "Mete la microSD en la computadora, o conecta la consola con su cable USB-C. La busco sola, no tienes que hacer nada más.";
                var asis = AvisoAsistente();
                if (asis != null) { X<TextBlock>("IconoAviso").Text = ""; X<TextBlock>("TituloAviso").Text = asis.Value.titulo; X<TextBlock>("TextoAviso").Text = asis.Value.texto; }
                aviso.Visibility = Visibility.Visible;
                X<TextBlock>("TextoMemoria").Text = "Sin memoria";
                X<System.Windows.Shapes.Ellipse>("PuntoMemoria").Fill = Util.Pincel("#FF8A8A");
                X<Button>("BotonExpulsar").IsEnabled = false;
                X<TextBlock>("TextoResumen").Text = "Conecta la memoria para ver tus juegos";
                MostrarModelo();
                tarjetas.Clear();
                X<Grid>("PanelJuegos").Visibility = Visibility.Collapsed;
                portadas?.Cancelar.Cancel(); expulsarAlTerminar = false;
                cancelarSalud?.Cancel(); X<Border>("TarjetaSalud").Visibility = Visibility.Collapsed;
            }
            else
            {
                aviso.Visibility = Visibility.Collapsed;
                X<System.Windows.Shapes.Ellipse>("PuntoMemoria").Fill = Util.Pincel("#5BE38F");
                X<Button>("BotonExpulsar").IsEnabled = true;
                MostrarEspacio(d!);
                MostrarModelo();
                AlConectarMemoria();
                _ = ContarJuegos();
                portadas = null;
                if (!MemoriaRed.EsRed(raiz)) IniciarPortadas();   // automático: busca las portadas que falten (por cable no: leer miles de archivos por red tarda muchísimo)
                _ = RevisarSalud();                    // automático: revisión rápida de la memoria
            }
            Refrescar();
        }

        void MostrarModelo()
        {
            var tarjeta = X<Border>("TarjetaModelo");
            if (raiz == null) { tarjeta.Visibility = Visibility.Collapsed; return; }
            try
            {
                string? arr = Detector.BuscarArranque();
                var info = Detector.Detectar(raiz, arr);
                string? huella = Huella.Asegurar(raiz, info);
                if (huella != null) info.Datos.Insert(0, new Dato { Titulo = "Huella", Valor = huella });
                if (MemoriaRed.EsRed(raiz) && Cable.UltimaHuella != null)
                {   // por cable no se ve la parte de arranque: el modelo lo dice la propia consola en su huella
                    if (Cable.UltimaHuella.TryGetValue("modelo", out var mo) && mo is string ms && ms != "") info.Modelo = ms;
                    info.Avisos.Clear();
                    info.Avisos.Add("Memoria abierta por el cable: la consola sigue prendida.");
                }
                X<TextBlock>("ModeloNombre").Text = info.Modelo;
                X<ItemsControl>("ModeloDatos").ItemsSource = info.Datos;
                X<ItemsControl>("ModeloAvisos").ItemsSource = info.Avisos;
                equipoNuevo = info.Nuevo;
                X<Button>("BotonGuardarEquipo").Visibility = info.Nuevo != null ? Visibility.Visible : Visibility.Collapsed;
                ActualizarVeredicto(info, arr);
                tarjeta.Visibility = Visibility.Visible;
            }
            catch { tarjeta.Visibility = Visibility.Collapsed; }
        }
        Dictionary<string, object>? equipoNuevo;

        bool revisandoCable, enviadoCable; string ultimoCable = "";
        void RevisarCable()
        {
            if (revisandoCable) return;
            revisandoCable = true;
            Task.Run(() => Cable.Revisar()).ContinueWith(t =>
            {
                revisandoCable = false;
                if (t.IsFaulted) return;
                var e = t.Result;
                string texto = Cable.Texto(e);
                X<TextBlock>("TextoCable").Text = texto.Replace("\n", "  ·  ");
                if (raiz == null && texto != "")
                {
                    X<TextBlock>("IconoAviso").Text = e.Huella != null ? "" : "";
                    if (e.Huella != null) X<TextBlock>("TituloAviso").Text = "Tu consola está conectada por cable";
                    if (X<Button>("BotonModoPc").IsEnabled) X<TextBlock>("TextoAviso").Text = texto;
                }
                X<StackPanel>("BotonesCable").Visibility = raiz == null && e.Huella != null ? Visibility.Visible : Visibility.Collapsed;
                X<Button>("BotonCompartirArriba").Visibility = raiz != null && e.Huella != null ? Visibility.Visible : Visibility.Collapsed;
                // Actualizaciones por cable: una vez por conexión, manda lo que la consola no tenga
                if (e.Huella == null) enviadoCable = false;
                else if (!enviadoCable)
                {
                    enviadoCable = true;
                    Task.Run(() => { try { return Actualizar.EnviarPendientes(); } catch (Exception ex) { return "✗ " + ex.Message; } })
                        .ContinueWith(r => { if (r.Result != "") X<TextBlock>("TextoCable").Text = "Actualizaciones por cable: " + r.Result; },
                            TaskScheduler.FromCurrentSynchronizationContext());
                }
                if (raiz == null && ultimoCable != "" && texto == "") X<TextBlock>("TituloAviso").Text = "Esperando nueva conexión";
                if (raiz == null && ultimoCable != "" && texto == "")
                    X<TextBlock>("TextoAviso").Text = TextoEquipoSinJuegos() ?? "Mete la microSD en la computadora, o conecta la consola con su cable USB-C. La busco sola, no tienes que hacer nada más.";
                // reporte para Claude cada vez que cambia lo que se ve por el cable
                string clave = texto.Split('\n')[0] + "|" + e.Usb + e.Red;
                if (clave != ultimoCable)
                {
                    ultimoCable = texto == "" ? "" : clave;
                    if (texto == "" && e.Usb == "" && e.Red == "") return;
                    try
                    {
                        Directory.CreateDirectory(Reporte.Carpeta);
                        var js = new System.Web.Script.Serialization.JavaScriptSerializer();
                        File.WriteAllText(Path.Combine(Reporte.Carpeta, DateTime.Now.ToString("yyyy-MM-dd_HHmmss") + "_conexion-cable.txt"),
                            "CONEXIÓN POR CABLE  " + DateTime.Now.ToString("s") + "\n\n" + texto + "\n\n== USB\n" + e.Usb + "\n== RED\n" + e.Red +
                            "\n== HUELLA\n" + (e.Huella != null ? js.Serialize(e.Huella) : "(no respondió)") + "\n\n== ÚLTIMO ERROR\n" + e.Error + "\n",
                            new System.Text.UTF8Encoding(false));
                    }
                    catch { }
                }
            }, TaskScheduler.FromCurrentSynchronizationContext());
        }

        void GuardarEquipo()
        {
            if (equipoNuevo == null) return;
            try
            {
                Equipos.Agregar(equipoNuevo);
                MessageBox.Show("Listo, lo guardé en la lista de equipos (dispositivos.json, junto a MaxiCarga).\nMándame fotos o su número de serie para completarlo.",
                    "MaxiCarga", MessageBoxButton.OK, MessageBoxImage.Information);
                MostrarModelo();
            }
            catch (Exception ex) { MessageBox.Show("No pude guardarlo: " + ex.Message, "MaxiCarga"); }
        }

        // Memoria sin juegos de MaximotOS pero con arranque conocido (por ejemplo una Raspberry): se dice qué equipo es.
        string? TextoEquipoSinJuegos()
        {
            string? a = Detector.BuscarArranque();
            if (a == null) return null;
            var info = Detector.Detectar(null, a);
            return $"Encontré la memoria de un equipo «{info.Modelo}» ({a.TrimEnd('\\')}), pero todavía no tiene MaximotOS con juegos.\n" +
                   string.Join("  ·  ", info.Datos.Select(d => d.Titulo + ": " + d.Valor));
        }

        // ------------------------------------------------ cambiar nombre de una consola
        void ModoEditar(bool si)
        {
            X<DockPanel>("FilaTitulo").Visibility = si ? Visibility.Collapsed : Visibility.Visible;
            X<DockPanel>("FilaEditar").Visibility = si ? Visibility.Visible : Visibility.Collapsed;
            if (si && consolaAbierta != null)
            {
                var tb = X<TextBox>("EditarNombre");
                tb.Text = consolaAbierta.Nombre; tb.Focus(); tb.SelectAll();
            }
        }

        void GuardarNombre()
        {
            if (raiz == null || consolaAbierta == null) return;
            string nuevo = X<TextBox>("EditarNombre").Text.Trim();
            if (nuevo == "") return;
            try
            {
                Nombres.Guardar(raiz, consolaAbierta.Sistema, nuevo);
                consolaAbierta.NombreVisible = nuevo;
                X<TextBlock>("TituloJuegos").Text = nuevo;
                X<TextBlock>("SubtituloJuegos").Text = "✓ Nombre guardado. En la consola se verá así la próxima vez que la prendas.";
                ModoEditar(false);
                FiltrarTarjetas();
            }
            catch (Exception ex) { MessageBox.Show(ex.Message, "MaxiCarga", MessageBoxButton.OK, MessageBoxImage.Information); }
        }

        void MostrarEspacio(DriveInfo d)
        {
            try { X<TextBlock>("TextoMemoria").Text = $"Memoria {d.Name.TrimEnd('\\')}  ·  {Util.Tam(d.AvailableFreeSpace)} libres de {Util.Tam(d.TotalSize)}"; } catch { }
        }

        async Task ContarJuegos()
        {
            cancelarConteo?.Cancel();
            var cancel = cancelarConteo = new CancellationTokenSource();
            string? r = raiz;
            if (r == null) return;
            X<TextBlock>("TextoResumen").Text = "Contando tus juegos...";
            List<TarjetaConsola> lista;
            try { lista = await ContarEn(r, cancel); }
            catch (Exception ex) { X<TextBlock>("TextoResumen").Text = "No pude contar los juegos: " + ex.Message; return; }
            if (cancel.IsCancellationRequested || r != raiz) return;
            try
            {
                todasLasTarjetas = lista.OrderByDescending(t => t.Sistema.Carpeta == "maximotogames").ThenByDescending(t => t.Cantidad > 0).ThenBy(t => t.Nombre).ToList();
                FiltrarTarjetas();
            }
            catch (Exception ex) { X<TextBlock>("TextoResumen").Text = "Error al mostrar consolas: " + ex.Message; }
        }

        static Task<List<TarjetaConsola>> ContarEn(string r, CancellationTokenSource cancel)
        {
            return Task.Run(() =>
            {
                var res = new List<TarjetaConsola>();
                int i = 0;
                foreach (var s in Catalogo.Sistemas)
                {
                    if (cancel.IsCancellationRequested) break;
                    string dir = Path.Combine(r, s.Carpeta.Replace('/', '\\'));
                    int n = 0, con = 0; string? muestra = null;
                    if (s.Carpeta == "maximotogames") n = SoloArchivos(dir, false).Count(f => f.EndsWith(".sh", StringComparison.OrdinalIgnoreCase));
                    else
                    {
                        var hechas = Directory.Exists(dir) ? Portadas.Hechas(dir) : new Dictionary<string, string>();
                        foreach (var f in SoloArchivos(dir, true))
                        {
                            if (!Catalogo.EsJuegoDe(s, f)) continue;
                            n++;
                            if (hechas.Count > 0 && hechas.TryGetValue(Portadas.RelSinExt(dir, f), out var img)) { con++; if (muestra == null) muestra = img; }
                        }
                    }
                    string? tema = Nombres.DirTema(r, s); string? foto = tema != null && File.Exists(Path.Combine(tema, "system.png")) ? Path.Combine(tema, "system.png") : null;
                    res.Add(new TarjetaConsola { Sistema = s, Cantidad = n, ConPortada = con, RutaMuestra = muestra, RutaFoto = foto, NombreVisible = Nombres.Leer(r, s), Color = Util.Pincel(coloresTarjeta[i++ % coloresTarjeta.Length]) });
                }
                return res;
            });
        }

        public static IEnumerable<string> Archivos(string dir, bool subcarpetas) => SoloArchivos(dir, subcarpetas);
        static IEnumerable<string> SoloArchivos(string dir, bool subcarpetas)
        {
            if (!Directory.Exists(dir)) yield break;
            var pendientes = new Stack<string>(); pendientes.Push(dir);
            string[] saltar = { "images", "videos", "media", "manuals", "snap", "snaps", "boxart", "downloaded_images", "downloaded_videos", "default_images", "imgs" };
            while (pendientes.Count > 0)
            {
                string d = pendientes.Pop();
                string[] archivos = new string[0], dirs = new string[0];
                try { archivos = Directory.GetFiles(d); if (subcarpetas) dirs = Directory.GetDirectories(d); } catch { }
                foreach (var a in archivos) yield return a;
                foreach (var s in dirs) if (!saltar.Contains(Path.GetFileName(s).ToLowerInvariant())) pendientes.Push(s);
            }
        }

        void FiltrarTarjetas()
        {
            bool todas = X<CheckBox>("VerTodas").IsChecked == true;
            tarjetas.Clear();
            foreach (var t in todasLasTarjetas.Where(t => todas || t.Cantidad > 0)) tarjetas.Add(t);
            int juegos = todasLasTarjetas.Sum(t => t.Cantidad), con = todasLasTarjetas.Count(t => t.Cantidad > 0);
            int conP = todasLasTarjetas.Sum(t => t.ConPortada);
            X<TextBlock>("TextoResumen").Text = $"{juegos:N0} juegos en {con} consolas  ·  {conP:N0} con portada";
        }

        void AbrirConsola(TarjetaConsola t)
        {
            if (raiz == null) return;
            consolaAbierta = t;
            string dir = Path.Combine(raiz, t.Carpeta.Replace('/', '\\'));
            var hechas = Portadas.Hechas(dir);
            juegosAbiertos = SoloArchivos(dir, t.Carpeta != "maximotogames")
                .Where(f => t.Carpeta == "maximotogames" ? f.EndsWith(".sh", StringComparison.OrdinalIgnoreCase) : Catalogo.EsJuegoDe(t.Sistema, f))
                .Select(f =>
                {
                    long l = 0; try { l = new FileInfo(f).Length; } catch { }
                    hechas.TryGetValue(Portadas.RelSinExt(dir, f), out var p);
                    return new JuegoEnMemoria { Nombre = Path.GetFileNameWithoutExtension(f), Tamano = Util.Tam(l), RutaPortada = p };
                })
                .OrderBy(j => j.Nombre, StringComparer.CurrentCultureIgnoreCase).ToList();
            ModoEditar(false);
            X<TextBlock>("TituloJuegos").Text = t.Nombre;
            int conP = juegosAbiertos.Count(j => j.RutaPortada != null);
            X<TextBlock>("SubtituloJuegos").Text = $"{t.TextoCantidad}  ·  {conP:N0} con portada  ·  carpeta {t.Carpeta}";
            X<Button>("BotonPortadasConsola").Visibility = Portadas.Tiene(t.Carpeta) && conP < juegosAbiertos.Count ? Visibility.Visible : Visibility.Collapsed;
            X<TextBox>("BuscarJuego").Text = "";
            FiltrarJuegos();
            X<Grid>("PanelJuegos").Visibility = Visibility.Visible;
            X<TextBox>("BuscarJuego").Focus();
        }

        void FiltrarJuegos()
        {
            string q = X<TextBox>("BuscarJuego").Text.Trim();
            X<ListBox>("ListaJuegos").ItemsSource = q == "" ? juegosAbiertos : juegosAbiertos.Where(j => j.Nombre.IndexOf(q, StringComparison.CurrentCultureIgnoreCase) >= 0).ToList();
        }

        // ------------------------------------------------ arrastrar y lista
        void Iluminar(DragEventArgs e, bool si)
        {
            bool archivos = e.Data.GetDataPresent(DataFormats.FileDrop);
            if (si) { e.Effects = archivos && !cargando ? DragDropEffects.Copy : DragDropEffects.None; e.Handled = true; }
            var borde = X<System.Windows.Shapes.Rectangle>("BordeZona");
            borde.Stroke = Util.Pincel(si && archivos ? "#5B3FD9" : "#B9A9F2");
            borde.Fill = Util.Pincel(si && archivos ? "#ECE6FF" : "#F7F4FF");
            X<TextBlock>("TextoZona").Text = si && archivos ? "¡Suéltalos aquí!" : "Arrastra aquí tus juegos";
        }

        void ElegirArchivos()
        {
            if (cargando) return;
            var dlg = new Microsoft.Win32.OpenFileDialog { Multiselect = true, Title = "Elige los juegos que quieres cargar" };
            if (dlg.ShowDialog(Ventana) == true) Agregar(dlg.FileNames);
        }

        void Agregar(string[] rutas)
        {
            if (cargando) return;
            var archivos = new List<string>();
            foreach (var r in rutas)
            {
                if (Directory.Exists(r)) archivos.AddRange(SoloArchivos(r, true));
                else if (File.Exists(r)) archivos.Add(r);
            }
            int ignorados = 0;
            foreach (var a in archivos)
            {
                string ext = Path.GetExtension(a).ToLowerInvariant();
                bool p8 = a.EndsWith(".p8.png", StringComparison.OrdinalIgnoreCase);
                if (!p8 && (Catalogo.NoJuego.Contains(ext) || ext == ".png" || ext == "")) { ignorados++; continue; }
                if (cola.Any(i => string.Equals(i.Ruta, a, StringComparison.OrdinalIgnoreCase))) continue;
                long tam = 0; try { tam = new FileInfo(a).Length; } catch { }
                var it = new ItemCarga { Ruta = a, Tamano = tam };
                Catalogo.Clasificar(it);
                it.Cambio = Refrescar;
                cola.Add(it);
            }
            if (ignorados > 0)
                X<TextBlock>("TextoZona").Text = ignorados == 1 ? "Ignoré 1 archivo que no es juego" : $"Ignoré {ignorados} archivos que no son juegos";
            Refrescar();
        }

        void ClicGeneral(object sender, RoutedEventArgs e)
        {
            if (e.OriginalSource is Button b)
            {
                if (b.Name == "Quitar" && b.Tag is ItemCarga it && it.Editable) cola.Remove(it);
                else if (b.Name == "Tarjeta" && b.Tag is TarjetaConsola t) AbrirConsola(t);
                else if (b.Name == "FotoConsola" && b.Tag is TarjetaConsola tf) { e.Handled = true; AbrirFoto(tf); }
            }
        }

        void Refrescar()
        {
            int pendientes = cola.Count(i => i.Editable && i.Sistema != null);
            int sinConsola = cola.Count(i => i.Editable && i.Sistema == null);
            X<TextBlock>("TextoListaVacia").Visibility = cola.Count == 0 ? Visibility.Visible : Visibility.Collapsed;
            X<Button>("BotonCargar").IsEnabled = !cargando && raiz != null && pendientes > 0;
            X<Button>("BotonLimpiar").IsEnabled = !cargando && cola.Count > 0;
            long bytes = cola.Where(i => i.Editable && i.Sistema != null).Sum(i => i.Tamano);
            X<TextBlock>("TextoBotonCargar").Text = cargando ? "Cargando..." : pendientes == 0 ? "Cargar ahora" : $"Cargar ahora  ({pendientes} · {Util.Tam(bytes)})";
            X<Border>("BarraFaltan").Visibility = sinConsola > 0 && !cargando ? Visibility.Visible : Visibility.Collapsed;
            X<TextBlock>("TextoFaltan").Text = sinConsola == 1 ? "1 juego no dice de qué consola es." : $"{sinConsola} juegos no dicen de qué consola son.";
        }

        // ------------------------------------------------ cargar
        async Task Cargar()
        {
            if (raiz == null || cargando) return;
            var lote = cola.Where(i => i.Editable && i.Sistema != null).ToList();
            if (lote.Count == 0) return;
            string r = raiz;
            long total = lote.Sum(i => i.Tamano);
            try
            {
                long libre = new DriveInfo(r).AvailableFreeSpace;
                if (total > libre - (50L << 20))
                {
                    MessageBox.Show($"No caben: son {Util.Tam(total)} y la memoria tiene {Util.Tam(libre)} libres.\nQuita algunos juegos de la lista.", "MaxiCarga", MessageBoxButton.OK, MessageBoxImage.Information);
                    return;
                }
            }
            catch { }

            cargando = true; Refrescar();
            X<Grid>("PanelProgreso").Visibility = Visibility.Visible;
            var barra = X<ProgressBar>("BarraTotal"); var texto = X<TextBlock>("TextoProgreso");
            long hechos = 0; var reloj = Stopwatch.StartNew();
            var tocadas = new Dictionary<string, List<string>>();   // carpeta -> archivos nuevos (para gamelist)
            int ok = 0, errores = 0, yaEstaban = 0;

            foreach (var it in lote)
            {
                var sis = it.Sistema!;
                string dirDestino = Path.Combine(r, sis.Carpeta.Replace('/', '\\'));
                string destino = Path.Combine(dirDestino, it.Nombre);
                it.Estado = EstadoCarga.Copiando; it.Progreso = 0;
                X<ListBox>("ListaCarga").ScrollIntoView(it);
                long baseHechos = hechos;
                try
                {
                    if (File.Exists(destino) && new FileInfo(destino).Length == it.Tamano)
                    {
                        it.Estado = EstadoCarga.YaEstaba; yaEstaban++; hechos += it.Tamano; continue;
                    }
                    var progreso = new Progress<long>(b =>
                    {
                        it.Progreso = it.Tamano == 0 ? 100 : b * 100.0 / it.Tamano;
                        long h = baseHechos + b; double seg = reloj.Elapsed.TotalSeconds;
                        barra.Value = total == 0 ? 100 : h * 100.0 / total;
                        double vel = seg > 0.5 ? h / seg : 0;
                        string falta = vel > 0 ? Falta((total - h) / vel) : "";
                        texto.Text = $"{Util.Tam(h)} de {Util.Tam(total)}   ·   {(vel > 0 ? Util.Tam((long)vel) + "/s" : "")}   {falta}";
                    });
                    await Task.Run(() => Copiar(it.Ruta, dirDestino, destino, progreso));
                    hechos = baseHechos + it.Tamano;
                    it.Estado = EstadoCarga.Listo; ok++;
                    if (!tocadas.TryGetValue(sis.Carpeta, out var l)) tocadas[sis.Carpeta] = l = new List<string>();
                    l.Add(it.Nombre);
                }
                catch (Exception ex)
                {
                    it.Error = !Directory.Exists(r) ? "se desconectó la memoria" : ex is IOException && ex.HResult == unchecked((int)0x80070070) ? "ya no hay espacio" : ex.Message;
                    it.Estado = EstadoCarga.Error; errores++;
                    if (!Directory.Exists(r)) break;
                }
            }

            foreach (var kv in tocadas) AgregarAGamelist(r, kv.Key, kv.Value);

            cargando = false;
            barra.Value = 100;
            texto.Text = errores == 0 ? $"¡Listo! {ok} cargados" + (yaEstaban > 0 ? $", {yaEstaban} ya estaban" : "") : $"{ok} cargados, {errores} con problema";
            Refrescar();
            _ = ContarJuegos();
            if (ok > 0) IniciarPortadas();   // portadas de los juegos recién cargados
            if (ok > 0)
                MessageBox.Show($"¡Listo! Se cargaron {ok} juegos." + (yaEstaban > 0 ? $"\n{yaEstaban} ya estaban en la memoria." : "") +
                    (PortadasAuto ? "\n\nAhora busco sus portadas (lo ves arriba). Cuando toques \"Expulsar memoria\" te aviso si faltan." : "\n\nAhora toca \"Expulsar memoria\" y métela a la consola.") +
                    "\nSi no ves los juegos nuevos: en la consola, Start → Opciones listas de juego → Actualizar lista de juegos.",
                    "MaxiCarga", MessageBoxButton.OK, MessageBoxImage.Information);
        }

        static string Falta(double seg)
        {
            if (seg < 60) return "· casi listo";
            if (seg < 3600) return $"· faltan {Math.Ceiling(seg / 60)} min";
            return $"· faltan {Math.Floor(seg / 3600)} h {Math.Ceiling(seg % 3600 / 60)} min";
        }

        // Copia a un archivo temporal y lo renombra al final: si se cae la memoria no queda un juego a medias.
        static void Copiar(string origen, string dir, string destino, IProgress<long> progreso)
        {
            Directory.CreateDirectory(dir);
            string tmp = destino + ".maxicarga-tmp";
            var buf = new byte[4 << 20];
            long hecho = 0; var ultimo = Stopwatch.StartNew();
            using (var i = new FileStream(origen, FileMode.Open, FileAccess.Read, FileShare.Read, 1 << 16, FileOptions.SequentialScan))
            using (var o = new FileStream(tmp, FileMode.Create, FileAccess.Write, FileShare.None, 1 << 16))
            {
                int n;
                while ((n = i.Read(buf, 0, buf.Length)) > 0)
                {
                    o.Write(buf, 0, n); hecho += n;
                    if (ultimo.ElapsedMilliseconds > 150) { progreso.Report(hecho); ultimo.Restart(); }
                }
                o.Flush(true);
            }
            if (File.Exists(destino)) File.Delete(destino); // mismo nombre pero distinto tamaño: se reemplaza
            File.Move(tmp, destino);
            progreso.Report(hecho);
        }

        // La lista de juegos de la consola (gamelist.xml): se agregan los nuevos para que aparezcan.
        // Se guarda copia la primera vez (gamelist.xml.antes-maxicarga). Si no existe la lista, la consola los encuentra sola.
        static void AgregarAGamelist(string raiz, string carpeta, List<string> archivos)
        {
            try
            {
                string gl = Path.Combine(raiz, carpeta.Replace('/', '\\'), "gamelist.xml");
                if (!File.Exists(gl)) return;
                var doc = new XmlDocument { PreserveWhitespace = false };
                doc.Load(gl);
                var lista = doc.DocumentElement;
                if (lista == null) return;
                var ya = new HashSet<string>(lista.SelectNodes("game/path")!.Cast<XmlNode>().Select(n => n.InnerText.Trim()), StringComparer.OrdinalIgnoreCase);
                int nuevos = 0;
                foreach (var a in archivos)
                {
                    string ruta = "./" + a;
                    if (ya.Contains(ruta)) continue;
                    var g = doc.CreateElement("game");
                    var p = doc.CreateElement("path"); p.InnerText = ruta; g.AppendChild(p);
                    var n = doc.CreateElement("name"); n.InnerText = Path.GetFileNameWithoutExtension(a); g.AppendChild(n);
                    lista.AppendChild(g); nuevos++;
                }
                if (nuevos == 0) return;
                string copia = gl + ".antes-maxicarga";
                if (!File.Exists(copia)) File.Copy(gl, copia);
                var ajustes = new XmlWriterSettings { Indent = true, IndentChars = "\t", Encoding = new System.Text.UTF8Encoding(false) };
                using (var w = XmlWriter.Create(gl + ".maxicarga-tmp", ajustes)) doc.Save(w);
                File.Copy(gl + ".maxicarga-tmp", gl, true);
                File.Delete(gl + ".maxicarga-tmp");
            }
            catch { /* si la lista está dañada no se toca: la consola igual ve los archivos al actualizar */ }
        }

        // ------------------------------------------------ expulsar
        async Task Expulsar()
        {
            if (raiz == null || cargando) return;
            if (!await AntesDeExpulsar()) return;
            string r = raiz;
            expulsando = true;
            X<Button>("BotonExpulsar").IsEnabled = false;
            X<Grid>("PanelJuegos").Visibility = Visibility.Collapsed;
            cancelarConteo?.Cancel();
            var aviso = X<Border>("Aviso");
            X<TextBlock>("IconoAviso").Text = "\uE895";
            X<TextBlock>("TituloAviso").Text = "Expulsando la memoria...";
            X<TextBlock>("TextoAviso").Text = "Espera un momento, no la saques todavía.";
            aviso.Visibility = Visibility.Visible;
            await Task.Delay(400);

            bool listo = false;
            if (MemoriaRed.EsRed(r)) { MemoriaRed.Cerrar(); listo = true; }   // memoria por cable: solo se cierra la unidad de red
            else try
            {
                var tipo = Type.GetTypeFromProgID("Shell.Application");
                object shell = Activator.CreateInstance(tipo!)!;
                object carpeta = tipo!.InvokeMember("NameSpace", BindingFlags.InvokeMethod, null, shell, new object[] { 17 })!; // "Este equipo"
                object item = carpeta.GetType().InvokeMember("ParseName", BindingFlags.InvokeMethod, null, carpeta, new object[] { r })!;
                item.GetType().InvokeMember("InvokeVerb", BindingFlags.InvokeMethod, null, item, new object[] { "Eject" });
            }
            catch { }
            for (int i = 0; i < 40 && !listo; i++)
            {
                await Task.Delay(250);
                try { listo = !new DriveInfo(r).IsReady || !Directory.Exists(r); } catch { listo = true; }
            }
            if (listo)
            {
                X<TextBlock>("IconoAviso").Text = "\uE73E";
                X<TextBlock>("TituloAviso").Text = "¡Ya puedes sacar la memoria!";
                X<TextBlock>("TextoAviso").Text = "Métela a la consola y a jugar. Cuando conectes otra memoria, aquí aparece sola.";
                raiz = null;
                tarjetas.Clear();
                X<TextBlock>("TextoMemoria").Text = "Sin memoria";
                X<System.Windows.Shapes.Ellipse>("PuntoMemoria").Fill = Util.Pincel("#FF8A8A");
                await Task.Delay(4000);
                expulsando = false;
                // Antes se quedaba en "¡Ya puedes sacar la memoria!": raiz ya era null, BuscarMemoria
                // no veía cambio y solo actualizaba el texto. Ahora se pone la pantalla de espera.
                if (raiz == null)
                {
                    X<TextBlock>("IconoAviso").Text = "";
                    X<TextBlock>("TituloAviso").Text = "Esperando nueva conexión";
                    X<TextBlock>("TextoAviso").Text = TextoEquipoSinJuegos() ?? "Mete la microSD en la computadora, o conecta la consola con su cable USB-C. La busco sola, no tienes que hacer nada más.";
                    X<Button>("BotonExpulsar").IsEnabled = false;
                }
                BuscarMemoria();
            }
            else
            {
                expulsando = false;
                aviso.Visibility = Visibility.Collapsed;
                X<Button>("BotonExpulsar").IsEnabled = true;
                MessageBox.Show("Windows no dejó expulsarla: algún programa la está usando (por ejemplo una ventana del Explorador abierta en la memoria).\nCiérralo y vuelve a intentar.",
                    "MaxiCarga", MessageBoxButton.OK, MessageBoxImage.Information);
            }
        }
    }
}
