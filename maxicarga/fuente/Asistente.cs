// MaxiCarga - Asistente "Instalar MaximotOS" y pantalla de inicio del equipo.
// Pasos: 1 Respaldar · 2 Personalizar · 3 Instalar · 4 Prender · 5 Juegos · 6 ¡Listo!
using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Threading;
using System.Threading.Tasks;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Media.Imaging;

namespace MaxiCarga
{
    // ---------------------------------------------------------------- logo de arranque con el nombre
    static class LogoArranque
    {
        // Tamaño del logo actual de la consola (BOOT/logo.bmp); si no se puede leer, 720 × 720.
        public static (int w, int h) Medida(string? arranque)
        {
            try
            {
                using (var r = new BinaryReader(File.OpenRead(Path.Combine(arranque!, "logo.bmp"))))
                {
                    r.BaseStream.Seek(18, SeekOrigin.Begin);
                    int w = r.ReadInt32(), h = Math.Abs(r.ReadInt32());
                    if (w > 100 && h > 100 && w < 4000 && h < 4000) return (w, h);
                }
            }
            catch { }
            return (720, 720);
        }

        public static BitmapSource Dibujar(int w, int h, string nombre, string logoPng)
        {
            var v = new DrawingVisual();
            using (var g = v.RenderOpen())
            {
                g.DrawRectangle(Util.Pincel("#0E0716"), null, new Rect(0, 0, w, h));
                double lado = Math.Min(w, h);
                try
                {
                    var img = new BitmapImage();
                    img.BeginInit(); img.CacheOption = BitmapCacheOption.OnLoad; img.UriSource = new Uri(logoPng); img.EndInit();
                    double s = lado * 0.66 / Math.Max(img.PixelWidth, img.PixelHeight);
                    double iw = img.PixelWidth * s, ih = img.PixelHeight * s;
                    g.DrawImage(img, new Rect((w - iw) / 2, h * 0.42 - ih / 2, iw, ih));
                }
                catch { }
                string texto = string.IsNullOrWhiteSpace(nombre) ? "MaximotOS" : "Consola de " + nombre.Trim();
                var ft = new FormattedText(texto, System.Globalization.CultureInfo.CurrentCulture, FlowDirection.LeftToRight,
                    new Typeface(new FontFamily("Segoe UI"), FontStyles.Normal, FontWeights.Black, FontStretches.Normal), lado * 0.075, Util.Pincel("#FFD23F"), 1.0)
                { MaxTextWidth = w * 0.9, TextAlignment = TextAlignment.Center, MaxLineCount = 2, Trimming = TextTrimming.CharacterEllipsis };
                g.DrawText(ft, new Point(w * 0.05, h * 0.80 - ft.Height / 2));
            }
            var rt = new RenderTargetBitmap(w, h, 96, 96, PixelFormats.Pbgra32);
            rt.Render(v); rt.Freeze();
            return rt;
        }

        // BMP de 24 bits sin compresión (el que lee el arranque de la consola).
        public static byte[] Bmp(BitmapSource b)
        {
            var c = new FormatConvertedBitmap(b, PixelFormats.Bgr24, null, 0);
            int w = c.PixelWidth, h = c.PixelHeight, fila = w * 3, rel = (fila + 3) / 4 * 4;
            var pix = new byte[fila * h]; c.CopyPixels(pix, fila, 0);
            using (var ms = new MemoryStream())
            using (var o = new BinaryWriter(ms))
            {
                o.Write((byte)'B'); o.Write((byte)'M'); o.Write(54 + rel * h); o.Write(0); o.Write(54);
                o.Write(40); o.Write(w); o.Write(h); o.Write((short)1); o.Write((short)24); o.Write(0); o.Write(rel * h); o.Write(2835); o.Write(2835); o.Write(0); o.Write(0);
                var relleno = new byte[rel - fila];
                for (int y = h - 1; y >= 0; y--) { o.Write(pix, y * fila, fila); o.Write(relleno); }
                o.Flush(); return ms.ToArray();
            }
        }
    }

    // ---------------------------------------------------------------- paquete de actualización (tar)
    // El arranque de ArkOS4Clone busca /roms/update-arkos.tar, saca VERSION, install.sh, CHUNKS y META
    // y corre install.sh como administrador antes de abrir el menú. Luego borra el paquete y se apaga.
    static class Tar
    {
        public static void Escribir(string ruta, IEnumerable<(string nombre, byte[] datos)> archivos)
        {
            using (var o = new FileStream(ruta + ".tmp", FileMode.Create))
            {
                foreach (var (nombre, datos) in archivos)
                {
                    var h = new byte[512];
                    void Pon(int pos, string s) { var b = System.Text.Encoding.ASCII.GetBytes(s); Array.Copy(b, 0, h, pos, b.Length); }
                    Pon(0, nombre); Pon(100, "0000755\0"); Pon(108, "0000000\0"); Pon(116, "0000000\0");
                    Pon(124, Convert.ToString(datos.Length, 8).PadLeft(11, '0') + "\0");
                    Pon(136, Convert.ToString(DateTimeOffset.UtcNow.ToUnixTimeSeconds(), 8).PadLeft(11, '0') + "\0");
                    Pon(148, "        "); h[156] = (byte)'0'; Pon(257, "ustar\0"); Pon(263, "00"); Pon(265, "root"); Pon(297, "root");
                    int suma = h.Sum(x => (int)x);
                    Pon(148, Convert.ToString(suma, 8).PadLeft(6, '0') + "\0 ");
                    o.Write(h, 0, 512); o.Write(datos, 0, datos.Length);
                    int resto = (512 - datos.Length % 512) % 512; o.Write(new byte[resto], 0, resto);
                }
                o.Write(new byte[1024], 0, 1024);
            }
            if (File.Exists(ruta)) File.Delete(ruta);
            File.Move(ruta + ".tmp", ruta);
        }
    }

    public partial class Principal
    {
        // Lo que va dejando el asistente
        string? respaldoSistema, respaldoJuegos;
        int paso = -1;                 // -1 = asistente cerrado
        bool instalado;                // paso 3 hecho en esta sesión
        DateTime instaladoEn;
        bool otaAutomatica;            // el sistema de la consola instala paquetes al arrancar
        string vistaActual = "equipo";
        static string Paquete => Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "paquete");
        static readonly string[] nombresPasos = { "Respaldar", "Personalizar", "Instalar", "Prender", "Juegos", "¡Listo!" };
        string estiloElegido = "Morado";

        void IniciarAsistente()
        {
            X<Button>("OpcionMaximot").Click += (s, e) => AbrirAsistente();
            X<Button>("OpcionJuegos").Click += (s, e) => Vista("juegos");
            X<Button>("BotonVolverJuegos").Click += (s, e) => Vista("equipo");
            X<Button>("BotonSalirAsistente").Click += (s, e) => { if (!trabajando) { paso = -1; Vista("equipo"); } };
            X<Button>("BotonAtras").Click += (s, e) => { if (paso > 0 && !trabajando) { paso--; MostrarPaso(); } };
            X<Button>("BotonSiguiente").Click += (s, e) => Siguiente();
            X<Button>("BotonRespaldarPaso").Click += (s, e) => AbrirRespaldo();
            X<CheckBox>("ChkYaRespalde").Checked += (s, e) => MostrarPaso();
            X<CheckBox>("ChkYaRespalde").Unchecked += (s, e) => MostrarPaso();
            X<TextBox>("NombreLogo").TextChanged += (s, e) => VistaPreviaLogo();
            foreach (var n in new[] { "Morado", "Claro", "Galaxia", "Rojo" })
            {
                var rb = X<RadioButton>("Estilo" + n); string nn = n;
                rb.Checked += (s, e) => { estiloElegido = nn; X<TextBlock>("TextoEstilo").Text = nn == "Morado" ? "Este es el que ya trae MaximotOS." : "Queda guardado; este estilo llega en la siguiente actualización de MaximotOS. Mientras, se usa Morado."; };
            }
            X<Button>("BotonInstalar").Click += async (s, e) => await InstalarMaximot();
            X<Button>("BotonGrabarCompleto").Click += (s, e) => AbrirRestaurar();
            X<Button>("BotonExpulsarPaso").Click += async (s, e) => await Expulsar();
            X<Button>("ElegirJuegosPaso").Click += (s, e) => { var c = ElegirCarpeta("Elige la carpeta del respaldo de tus juegos", respaldoJuegos ?? Ajuste("respaldoJuegos", "")); if (c != null) { X<TextBlock>("RutaJuegosPaso").Text = c; X<Button>("BotonRegresarJuegos").IsEnabled = true; } };
            X<Button>("BotonRegresarJuegos").Click += async (s, e) => await RegresarJuegos();
            X<Button>("BotonIrJuegos").Click += (s, e) => { paso = -1; Vista("juegos"); };
        }

        void Vista(string v)
        {
            vistaActual = v;
            X<Grid>("VistaEquipo").Visibility = v == "equipo" ? Visibility.Visible : Visibility.Collapsed;
            X<Grid>("VistaJuegos").Visibility = v == "juegos" ? Visibility.Visible : Visibility.Collapsed;
            X<Grid>("VistaAsistente").Visibility = v == "asistente" ? Visibility.Visible : Visibility.Collapsed;
        }

        // ---------- inicio: qué sistema trae y qué se le puede hacer
        void ActualizarVeredicto(InfoConsola info, string? arranque)
        {
            if (raiz == null) return;
            bool tieneMaximot = Directory.Exists(Path.Combine(raiz, "themes", "maximotos"));
            string version = "";
            try { version = File.ReadAllText(Path.Combine(raiz, "maximot-data", "version.txt")).Trim(); } catch { }
            string fb = "";
            try { if (arranque != null) fb = File.ReadAllText(Path.Combine(arranque, "firstboot.sh")); } catch { }
            otaAutomatica = fb.Contains("update-arkos.tar") && fb.Contains("install.sh");
            bool ark = arranque != null && File.Exists(Path.Combine(arranque, "boot.ini"));
            bool rpi = arranque != null && Detector.EsRaspberry(arranque);

            string icono, titulo, texto, colorIcono;
            bool puede = otaAutomatica && Directory.Exists(Paquete);
            if (tieneMaximot)
            {
                icono = ""; colorIcono = "#1F9D5B";
                titulo = "Tiene MaximotOS" + (version != "" ? " " + version : "");
                texto = puede ? "Puedes actualizarlo para recibir las mejoras más nuevas, o cargarle juegos." : "Ya puedes cargarle juegos.";
            }
            else if (ark && puede)
            {
                icono = ""; colorIcono = "#F08A24";
                titulo = "Trae el sistema de fábrica (ArkOS)";
                texto = "✓ Es compatible con MaximotOS. Te recomiendo instalarlo: abajo ves todo lo que gana.";
            }
            else if (rpi)
            {
                icono = ""; colorIcono = "#2B7BD8";
                titulo = "Es una Raspberry Pi";
                texto = "MaximotOS para Raspberry todavía se está preparando. Por ahora puedes respaldarla.";
            }
            else
            {
                icono = ""; colorIcono = "#6B6384";
                titulo = ark ? "Sistema ArkOS sin instalación automática" : "No reconozco su sistema";
                texto = "Todavía no es compatible con MaximotOS. Respáldala y manda el reporte para que trabajemos una versión para esta consola.";
            }
            X<TextBlock>("IconoVeredicto").Text = icono;
            X<Border>("FondoVeredicto").Background = Util.Pincel(colorIcono);
            X<TextBlock>("TituloVeredicto").Text = titulo;
            X<TextBlock>("TextoVeredicto").Text = texto;
            X<Button>("OpcionMaximot").IsEnabled = puede;
            // Tarjeta de MaximotOS: ya lo tiene / es compatible (te lo recomiendo, con sus mejoras) / todavía no es compatible
            var mejoras = X<ItemsControl>("MejorasMaximot");
            var pieOp = X<TextBlock>("PieOpcionMaximot");
            if (tieneMaximot)
            {
                X<TextBlock>("IconoOpcionMaximot").Text = ""; X<Border>("FondoOpcionMaximot").Background = Util.Pincel("#1F9D5B");
                X<TextBlock>("TituloOpcionMaximot").Text = "Ya tienes MaximotOS";
                X<TextBlock>("TextoOpcionMaximot").Text = "No necesitas instalarlo: tu consola ya lo tiene." + (puede ? " Cuando salga una versión nueva, la actualizas desde aquí." : "");
                mejoras.Visibility = Visibility.Collapsed;
                pieOp.Text = puede ? "Actualizar o reinstalar  →" : ""; pieOp.Visibility = puede ? Visibility.Visible : Visibility.Collapsed;
            }
            else if (puede)
            {
                X<TextBlock>("IconoOpcionMaximot").Text = ""; X<Border>("FondoOpcionMaximot").Background = Util.Pincel("#E5273F");
                X<TextBlock>("TituloOpcionMaximot").Text = "Te recomiendo instalar MaximotOS";
                X<TextBlock>("TextoOpcionMaximot").Text = $"✓ Tu {info.Modelo} es compatible. Esto es lo que gana:";
                mejoras.ItemsSource = new[]
                {
                    "Se cuida del calor: baja la velocidad si se calienta y se apaga antes de dañarse.",
                    "Escribe menos en la memoria, para que dure más.",
                    "Anota cada falla, para saber qué pasó si se traba.",
                    "Combo de botones para reiniciar cuando se congela.",
                    "Su propio menú con tu nombre, tu estilo y tus fotos de cada consola.",
                    "Sección Maximoto Games para los juegos que tú haces.",
                    "Pantallas de carga y portadas de tus juegos.",
                    "Antes de instalar, se respalda todo. No pierdes nada.",
                };
                mejoras.Visibility = Visibility.Visible;
                pieOp.Text = "Respaldar  →  Personalizar  →  Instalar  →  Prender"; pieOp.Visibility = Visibility.Visible;
            }
            else
            {
                X<TextBlock>("IconoOpcionMaximot").Text = ""; X<Border>("FondoOpcionMaximot").Background = Util.Pincel("#6B6384");
                X<TextBlock>("TituloOpcionMaximot").Text = "Todavía no es compatible";
                X<TextBlock>("TextoOpcionMaximot").Text = rpi
                    ? "MaximotOS para Raspberry todavía se está preparando. Respáldala y manda el reporte para trabajar su versión."
                    : $"Aún no hay MaximotOS para {(string.IsNullOrEmpty(info.Modelo) || info.Modelo == "Consola" ? "este equipo" : "tu " + info.Modelo)}. Respáldala y manda el reporte (botón Ver reportes, abajo) para que trabajemos una versión para esta consola.";
                mejoras.Visibility = Visibility.Collapsed;
                pieOp.Visibility = Visibility.Collapsed;
            }
            X<TextBlock>("TituloAsistente").Text = (tieneMaximot ? "Actualizar MaximotOS en tu " : "Instalar MaximotOS en tu ") + info.Modelo;
        }

        // ---------- asistente
        void AbrirAsistente()
        {
            paso = 0; instalado = false;
            X<CheckBox>("ChkYaRespalde").IsChecked = false;
            X<ProgressBar>("BarraInstalar").Value = 0; X<TextBlock>("TextoInstalar").Text = "";
            X<TextBlock>("RutaJuegosPaso").Text = respaldoJuegos ?? ""; X<Button>("BotonRegresarJuegos").IsEnabled = respaldoJuegos != null;
            VistaPreviaLogo();
            Vista("asistente");
            MostrarPaso();
        }

        void AlTerminarRespaldo() { if (paso == 0) MostrarPaso(); }

        bool PuedeSeguir() => paso switch
        {
            0 => (respaldoSistema != null && respaldoJuegos != null) || X<CheckBox>("ChkYaRespalde").IsChecked == true,
            1 => true,
            2 => instalado,
            3 => false,       // avanza solo cuando regresa la memoria con MaximotOS instalado
            4 => true,
            _ => false,
        };

        void Siguiente()
        {
            if (trabajando || !PuedeSeguir()) return;
            if (paso < nombresPasos.Length - 1) { paso++; MostrarPaso(); }
        }

        void MostrarPaso()
        {
            if (paso < 0) return;
            for (int i = 0; i < 6; i++) X<FrameworkElement>("Paso" + (i + 1)).Visibility = i == paso ? Visibility.Visible : Visibility.Collapsed;

            // Línea de pasos arriba
            var pasos = X<StackPanel>("Pasos"); pasos.Children.Clear();
            for (int i = 0; i < nombresPasos.Length; i++)
            {
                bool hecho = i < paso, actual = i == paso;
                var circulo = new Border
                {
                    Width = 30, Height = 30, CornerRadius = new CornerRadius(15),
                    Background = Util.Pincel(hecho ? "#1F9D5B" : actual ? "#5B3FD9" : "#E4DEF3"),
                    Child = new TextBlock
                    {
                        Text = hecho ? "" : (i + 1).ToString(), FontFamily = new FontFamily(hecho ? "Segoe MDL2 Assets" : "Segoe UI"),
                        Foreground = Util.Pincel(hecho || actual ? "#FFFFFF" : "#6B6384"), FontWeight = FontWeights.Bold, FontSize = 13,
                        HorizontalAlignment = HorizontalAlignment.Center, VerticalAlignment = VerticalAlignment.Center,
                    },
                };
                var etiqueta = new TextBlock
                {
                    Text = nombresPasos[i], Margin = new Thickness(8, 0, 0, 0), VerticalAlignment = VerticalAlignment.Center, FontSize = 14,
                    FontWeight = actual ? FontWeights.Bold : FontWeights.Normal, Foreground = Util.Pincel(actual ? "#1E1633" : "#6B6384"),
                };
                var p = new StackPanel { Orientation = Orientation.Horizontal };
                p.Children.Add(circulo); p.Children.Add(etiqueta);
                pasos.Children.Add(p);
                if (i < nombresPasos.Length - 1)
                    pasos.Children.Add(new Border { Width = 34, Height = 2, Margin = new Thickness(12, 0, 12, 0), VerticalAlignment = VerticalAlignment.Center, Background = Util.Pincel(hecho ? "#1F9D5B" : "#E4DEF3") });
            }

            // Paso 1: estado del respaldo
            X<TextBlock>("EstadoRespSistema").Text = respaldoSistema != null ? "✓  Sistema operativo respaldado en " + respaldoSistema : "○  Sistema operativo: falta respaldar";
            X<TextBlock>("EstadoRespJuegos").Text = respaldoJuegos != null ? "✓  Juegos respaldados en " + respaldoJuegos : "○  Juegos y partidas: falta respaldar";
            X<TextBlock>("EstadoRespSistema").Foreground = Util.Pincel(respaldoSistema != null ? "#1F9D5B" : "#6B6384");
            X<TextBlock>("EstadoRespJuegos").Foreground = Util.Pincel(respaldoJuegos != null ? "#1F9D5B" : "#6B6384");

            // Paso 3: qué se va a instalar
            X<TextBlock>("TextoAutomatica").Text = otaAutomatica
                ? "Tu consola se instala sola: al prenderla con la memoria adentro, verás una pantalla de instalación y luego se apagará."
                : "Este equipo no se instala solo.";

            // Paso 5: juegos
            if (paso == 4)
                X<TextBlock>("TextoJuegosPaso").Text = $"Tus juegos siguen en la memoria: MaximotOS no borró nada ({X<TextBlock>("TextoResumen").Text}).\nSi grabaste un sistema completo, regrésalos desde tu respaldo.";

            X<Button>("BotonAtras").Visibility = paso > 0 && paso < 5 ? Visibility.Visible : Visibility.Hidden;
            var sig = X<Button>("BotonSiguiente");
            sig.Visibility = paso < 5 ? Visibility.Visible : Visibility.Collapsed;
            sig.IsEnabled = PuedeSeguir() && !trabajando;
            sig.Content = paso switch { 0 => "Siguiente: personalizar", 1 => "Siguiente: instalar", 2 => "Siguiente: prender la consola", 3 => "Esperando la memoria…", 4 => "Terminar", _ => "Siguiente" };
            X<TextBlock>("TextoPaso").Text = $"Paso {paso + 1} de {nombresPasos.Length}";
        }

        void VistaPreviaLogo()
        {
            try
            {
                var (w, h) = LogoArranque.Medida(Detector.BuscarArranque());
                X<Image>("VistaLogo").Source = LogoArranque.Dibujar(w, h, X<TextBox>("NombreLogo").Text, Path.Combine(Paquete, "logo-maximotOS.png"));
                X<TextBlock>("MedidaLogo").Text = $"Pantalla de {w} × {h}";
            }
            catch (Exception ex) { X<TextBlock>("MedidaLogo").Text = "No pude dibujar la vista previa: " + ex.Message; }
        }

        // ---------- paso 3: instalar
        async Task InstalarMaximot()
        {
            if (raiz == null || trabajando) return;
            string roms = raiz; string? arranque = Detector.BuscarArranque();
            if (!Directory.Exists(Paquete)) { X<TextBlock>("TextoInstalar").Text = "Falta la carpeta «paquete» junto a MaxiCarga."; return; }
            var barra = X<ProgressBar>("BarraInstalar"); var texto = X<TextBlock>("TextoInstalar");
            var log = new List<string> { "INSTALAR MAXIMOTOS " + DateTime.Now.ToString("s"), "memoria: " + roms, "arranque: " + (arranque ?? "(no)"), "nombre: " + X<TextBox>("NombreLogo").Text, "estilo: " + estiloElegido };
            trabajando = true; X<Button>("BotonInstalar").IsEnabled = false; MostrarPaso();
            try
            {
                // 1) archivos de MaximotOS a la memoria (no pisa nombres de categorías ni la lista de juegos)
                var r = await Task.Run(() => Copiador.Copiar(Path.Combine(Paquete, "EASYROMS"), roms,
                    (p, t) => Ventana.Dispatcher.BeginInvoke(new Action(() => { barra.Value = p * 0.85; texto.Text = "Copiando MaximotOS: " + t; })),
                    CancellationToken.None, rel => rel.EndsWith("nombre.xml", StringComparison.OrdinalIgnoreCase) || rel.EndsWith("gamelist.xml", StringComparison.OrdinalIgnoreCase)));
                log.Add($"archivos: {r.Copiados} copiados, {r.Iguales} ya estaban, {r.Errores} errores"); log.AddRange(r.Fallas.Take(30));
                if (r.Errores > 0) throw new Exception($"{r.Errores} archivos no se pudieron copiar.");

                // 2) tus ajustes
                texto.Text = "Guardando tu nombre y estilo…"; barra.Value = 88;
                Directory.CreateDirectory(Path.Combine(roms, "maximot-data"));
                File.WriteAllText(Path.Combine(roms, "maximot-data", "ajustes.json"), new System.Web.Script.Serialization.JavaScriptSerializer().Serialize(
                    new Dictionary<string, object> { ["nombre"] = X<TextBox>("NombreLogo").Text.Trim(), ["estiloMenu"] = estiloElegido, ["fecha"] = DateTime.Now.ToString("s") }));

                // 3) logo de entrada con su nombre (el original se guarda una sola vez)
                if (arranque != null)
                {
                    texto.Text = "Poniendo tu logo de entrada…"; barra.Value = 91;
                    string logo = Path.Combine(arranque, "logo.bmp"), antes = Path.Combine(arranque, "logo-antes-maximotos.bmp");
                    if (File.Exists(logo) && !File.Exists(antes)) File.Copy(logo, antes);
                    var (w, h) = LogoArranque.Medida(arranque);
                    File.WriteAllBytes(logo + ".tmp", LogoArranque.Bmp(LogoArranque.Dibujar(w, h, X<TextBox>("NombreLogo").Text, Path.Combine(Paquete, "logo-maximotOS.png"))));
                    File.Copy(logo + ".tmp", logo, true); File.Delete(logo + ".tmp");
                    log.Add($"logo: {w}x{h} (original en logo-antes-maximotos.bmp)");
                }

                // 4) paquete que la consola instala al prenderla
                texto.Text = "Preparando la instalación en la consola…"; barra.Value = 95;
                string version = File.ReadAllText(Path.Combine(Paquete, "EASYROMS", "maximot-data", "version.txt")).Trim();
                var sh = File.ReadAllText(Path.Combine(Paquete, "instalar-maximotos.sh")).Replace("\r\n", "\n");
                Tar.Escribir(Path.Combine(roms, "update-arkos.tar"), new[]
                {
                    ("VERSION", System.Text.Encoding.ASCII.GetBytes("MaximotOS " + version + "\n")),
                    ("install.sh", new System.Text.UTF8Encoding(false).GetBytes(sh)),
                    ("CHUNKS", new byte[0]),
                    ("META", System.Text.Encoding.ASCII.GetBytes("maximotos\n")),
                });
                log.Add("paquete: update-arkos.tar (MaximotOS " + version + ")");
                barra.Value = 100;
                texto.Text = "✓ Todo listo en la memoria. Ahora toca prender la consola.";
                instalado = true; instaladoEn = DateTime.Now;
            }
            catch (Exception ex) { texto.Text = "No se pudo terminar: " + ex.Message + " No se borró nada; puedes intentar otra vez."; log.Add("ERROR: " + ex.Message); }
            finally
            {
                trabajando = false; X<Button>("BotonInstalar").IsEnabled = true; MostrarPaso();
                try { Directory.CreateDirectory(Reporte.Carpeta); File.WriteAllText(Path.Combine(Reporte.Carpeta, DateTime.Now.ToString("yyyy-MM-dd_HHmmss") + "_instalar-maximotos.txt"), string.Join("\r\n", log)); } catch { }
            }
        }

        // ---------- paso 4: la memoria regresa de la consola
        // Maximoto Games: si la memoria ya tiene la sección, le deja el motor LOVE de respaldo y los lanzadores al día
        // (solo los lanzadores hechos por MaximotOS; los demás archivos no se tocan)
        static string AsegurarMaximotoGames(string raiz)
        {
            try
            {
                string mg = Path.Combine(raiz, "maximotogames"), pg = Path.Combine(Paquete, "EASYROMS", "maximotogames");
                if (!Directory.Exists(mg) || !Directory.Exists(pg)) return "";
                int n = 0;
                string motor = Path.Combine(pg, ".motor-love");
                if (Directory.Exists(motor))
                    foreach (var f in Directory.GetFiles(motor, "*", SearchOption.AllDirectories))
                    {
                        string d = Path.Combine(mg, ".motor-love", f.Substring(motor.Length + 1));
                        if (File.Exists(d) && new FileInfo(d).Length == new FileInfo(f).Length) continue;
                        Directory.CreateDirectory(Path.GetDirectoryName(d)!); File.Copy(f, d, true); n++;
                    }
                foreach (var f in Directory.GetFiles(mg, "*.sh"))
                {
                    string txt = File.ReadAllText(f);
                    if (!txt.Contains("# Lanzador de un juego de Maximoto Games") || txt.Contains(".motor-love")) continue;
                    var m = System.Text.RegularExpressions.Regex.Match(txt, @"(?m)^JUEGO=(\S+)");
                    string? nuevo = Directory.GetFiles(pg, "*.sh").Select(File.ReadAllText).FirstOrDefault(t => t.Contains(".motor-love"));
                    if (!m.Success || nuevo == null) continue;
                    nuevo = System.Text.RegularExpressions.Regex.Replace(nuevo, @"(?m)^JUEGO=\S+", "JUEGO=" + m.Groups[1].Value);
                    File.Copy(f, f + ".antes", true);   // respaldo del lanzador anterior
                    File.WriteAllText(f, nuevo.Replace("\r\n", "\n"), new System.Text.UTF8Encoding(false)); n++;
                }
                // Instalador de la sección: si el de la memoria es distinto al de MaxiCarga, se actualiza en Tools
                // y se deja programado para que la consola lo corra sola al prender (maximot-data/al-prender)
                const string inst = "MaximotOS - Instalar Maximoto Games.sh";
                string ip = Path.Combine(Paquete, "EASYROMS", "tools", inst), im = Path.Combine(raiz, "tools", inst);
                if (File.Exists(ip) && (!File.Exists(im) || File.ReadAllText(im) != File.ReadAllText(ip)))
                {
                    Directory.CreateDirectory(Path.GetDirectoryName(im)!);
                    File.Copy(ip, im, true);
                    string ap = Path.Combine(raiz, "maximot-data", "al-prender");
                    Directory.CreateDirectory(ap);
                    File.Copy(ip, Path.Combine(ap, "1-instalar-maximoto-games.sh"), true);
                    n++;
                }
                return n > 0 ? $"Maximoto Games: puse el motor de juegos y {n} archivos al día." : "";
            }
            catch (Exception ex) { return "Maximoto Games: no pude ponerle el motor (" + ex.Message + ")"; }
        }

        // Tareas para la consola (carpeta "tareas" junto a MaxiCarga): se dejan en maximot-data/al-prender y la consola
        // las corre UNA vez al prender. No se vuelve a programar una que ya corrió igual (está en al-prender/hechas).
        static void ProgramarTareas(string raiz)
        {
            try
            {
                string origen = Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "tareas");
                if (!Directory.Exists(origen) || !Directory.Exists(Path.Combine(raiz, "maximot-data"))) return;
                string ap = Path.Combine(raiz, "maximot-data", "al-prender"), hechas = Path.Combine(ap, "hechas");
                foreach (var f in Directory.GetFiles(origen, "*.sh"))
                {
                    string n = Path.GetFileName(f), txt = File.ReadAllText(f).Replace("\r\n", "\n");
                    bool Igual(string p) { try { return File.Exists(p) && File.ReadAllText(p).Replace("\r\n", "\n") == txt; } catch { return false; } }
                    if (Igual(Path.Combine(ap, n)) || Igual(Path.Combine(hechas, n))) continue;
                    Directory.CreateDirectory(ap);
                    File.WriteAllText(Path.Combine(ap, n), txt, new System.Text.UTF8Encoding(false));
                }
                // Archivos que usan las tareas (p. ej. tareas\modo-pc\*.sh -> maximot-data\modo-pc\), siempre al día
                foreach (var dir in Directory.GetDirectories(origen))
                {
                    string dest = Path.Combine(raiz, "maximot-data", Path.GetFileName(dir));
                    foreach (var f in Directory.GetFiles(dir))
                    {
                        string d = Path.Combine(dest, Path.GetFileName(f));
                        Directory.CreateDirectory(dest);
                        if (f.EndsWith(".sh") || f.EndsWith(".py"))
                        {
                            string txt = File.ReadAllText(f).Replace("\r\n", "\n");
                            if (File.Exists(d) && File.ReadAllText(d).Replace("\r\n", "\n") == txt) continue;
                            File.WriteAllText(d, txt, new System.Text.UTF8Encoding(false));
                        }
                        else if (!File.Exists(d) || !File.ReadAllBytes(d).SequenceEqual(File.ReadAllBytes(f)))
                            File.Copy(f, d, true);   // binarios (el programa de Windows), tal cual
                    }
                }
            }
            catch { }
        }

        // Pantalla que sale al abrir y cerrar cada juego (perfmax/perfnorm muestran /roms/launchimages/loading.gif):
        // si la memoria trae la de ArkOS, las originales se mueven a launchimages/originales-arkos y se ponen las de MaximotOS.
        static void AsegurarPantallaCarga(string raiz)
        {
            try
            {
                string li = Path.Combine(raiz, "launchimages"), pl = Path.Combine(Paquete, "EASYROMS", "launchimages");
                if (!Directory.Exists(li) || !Directory.Exists(pl)) return;
                string resp = Path.Combine(li, "originales-arkos");
                foreach (var f in Directory.GetFiles(pl))
                {
                    string d = Path.Combine(li, Path.GetFileName(f));
                    if (File.Exists(d) && new FileInfo(d).Length == new FileInfo(f).Length) continue;
                    if (File.Exists(d))
                    {
                        Directory.CreateDirectory(resp);
                        string r = Path.Combine(resp, Path.GetFileName(f));
                        if (!File.Exists(r)) File.Move(d, r);   // solo se guarda el original la primera vez
                    }
                    File.Copy(f, d, true);
                }
            }
            catch { }
        }

        void AlConectarMemoria()
        {
            if (raiz != null) { var r = raiz; Task.Run(() => { AsegurarMaximotoGames(r); AsegurarPantallaCarga(r); ProgramarTareas(r); }); }
            if (paso < 0) { Vista("equipo"); return; }
            Vista("asistente");
            if (paso != 3 || raiz == null) { MostrarPaso(); return; }
            bool paqueteSigue = File.Exists(Path.Combine(raiz, "update-arkos.tar"));
            string reg = "";
            try { reg = File.ReadAllText(Path.Combine(raiz, "maximot-logs", "instalacion-maximotos.txt")); } catch { }
            var t = X<TextBlock>("TextoEsperando");
            if (!paqueteSigue && reg.Contains("LISTO"))
            {
                t.Text = "✓ La consola instaló MaximotOS.";
                paso = 4; MostrarPaso();
            }
            else if (paqueteSigue)
                t.Text = "La consola todavía no lo instala: mete la memoria en la consola y préndela. Verás la pantalla de instalación y se apagará sola.";
            else
                t.Text = "El paquete ya no está, pero no encuentro el registro de instalación. Prende la consola una vez y vuelve a conectar la memoria. Si sigue igual, pídeme que revise el reporte.";
        }

        // Texto del aviso mientras la memoria no está (en el paso 4)
        (string titulo, string texto)? AvisoAsistente() => paso == 3 && instalado
            ? ("Ahora, prende tu consola", "1. Mete la memoria en la consola.\n2. Préndela: verás «MaximotOS - instalando» y se apagará sola (unos 2 minutos).\n3. Préndela otra vez para ver tu logo y tu menú nuevo.\n4. Apágala y regresa la memoria a la computadora: aquí reviso que todo quedó bien.")
            : ((string, string)?)null;

        // ---------- paso 5: regresar juegos desde el respaldo
        async Task RegresarJuegos()
        {
            string origen = X<TextBlock>("RutaJuegosPaso").Text;
            if (raiz == null || origen == "" || !Directory.Exists(origen) || trabajando) return;
            string sub = Path.Combine(origen, "EASYROMS");
            if (Directory.Exists(sub)) origen = sub;
            string roms = raiz;
            var barra = X<ProgressBar>("BarraJuegosPaso"); var texto = X<TextBlock>("TextoJuegosProg");
            trabajando = true; X<Button>("BotonRegresarJuegos").IsEnabled = false; MostrarPaso();
            try
            {
                var r = await Task.Run(() => Copiador.Copiar(origen, roms,
                    (p, t) => Ventana.Dispatcher.BeginInvoke(new Action(() => { barra.Value = p; texto.Text = t; })),
                    CancellationToken.None, rel => true));   // lo que ya está en la memoria no se pisa (partidas nuevas)
                texto.Text = $"✓ Listo: {r.Copiados} archivos regresados, {r.Iguales} ya estaban" + (r.Errores > 0 ? $", {r.Errores} con error." : ".");
                _ = ContarJuegos();
            }
            catch (Exception ex) { texto.Text = "No se pudo terminar: " + ex.Message; }
            finally { trabajando = false; X<Button>("BotonRegresarJuegos").IsEnabled = true; MostrarPaso(); }
        }
    }
}
