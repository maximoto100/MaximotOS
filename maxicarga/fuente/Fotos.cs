// Foto de cada consola: la imagen que sale en el menú de MaximotOS (themes\maximotos\<consola>\system.png, 640x480).
// Cada quien pone la foto que quiera. El dibujo original se guarda UNA vez como system-original.png para poder regresarlo.
using System;
using System.IO;
using System.Linq;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Media.Imaging;

namespace MaxiCarga
{
    public partial class Principal
    {
        TarjetaConsola? fotoDe;
        BitmapSource? fotoLista;

        void IniciarFotos()
        {
            X<Button>("ElegirFoto").Click += (s, e) => ElegirFoto();
            X<Button>("CerrarFoto").Click += (s, e) => X<Grid>("PanelFoto").Visibility = Visibility.Collapsed;
            X<Button>("GuardarFoto").Click += (s, e) => GuardarFoto();
            X<Button>("RestaurarFoto").Click += (s, e) => RestaurarFoto();
        }

        void AbrirFoto(TarjetaConsola t)
        {
            if (raiz == null) return;
            string? tema = Nombres.DirTema(raiz, t.Sistema);
            if (tema == null)
            {
                MessageBox.Show("Esta consola todavía no tiene el menú MaximotOS.\nInstálalo primero y luego le pones tu foto.", "MaxiCarga", MessageBoxButton.OK, MessageBoxImage.Information);
                return;
            }
            fotoDe = t; fotoLista = null;
            X<TextBlock>("TituloFoto").Text = "Foto de " + t.Nombre;
            X<Image>("FotoAntes").Source = Util.Miniatura(Path.Combine(tema, "system.png"), 480);
            X<Image>("FotoNueva").Source = null;
            X<TextBlock>("TextoFotoNueva").Visibility = Visibility.Visible;
            X<TextBlock>("TextoFoto").Text = "Elige una foto: tuya, de tus amigos, de lo que quieras.";
            X<Button>("GuardarFoto").IsEnabled = false;
            X<Button>("RestaurarFoto").Visibility = File.Exists(Path.Combine(tema, "system-original.png")) ? Visibility.Visible : Visibility.Collapsed;
            X<Grid>("PanelFoto").Visibility = Visibility.Visible;
            ElegirFoto();
        }

        void ElegirFoto()
        {
            var dlg = new Microsoft.Win32.OpenFileDialog { Title = "Elige la foto para esta consola", Filter = "Fotos|*.jpg;*.jpeg;*.png;*.bmp;*.gif;*.webp;*.heic|Todos|*.*" };
            if (dlg.ShowDialog(Ventana) != true) return;
            try
            {
                fotoLista = Componer(Cargar(dlg.FileName));
                X<Image>("FotoNueva").Source = fotoLista;
                X<TextBlock>("TextoFotoNueva").Visibility = Visibility.Collapsed;
                X<TextBlock>("TextoFoto").Text = "¿Te gusta? Toca Guardar y sale en la consola.";
                X<Button>("GuardarFoto").IsEnabled = true;
            }
            catch (Exception ex)
            {
                X<TextBlock>("TextoFoto").Text = "No pude abrir esa foto (" + ex.Message + "). Prueba con una JPG o PNG.";
            }
        }

        // Abre la foto y la endereza (las fotos del celular traen la orientación aparte)
        static BitmapSource Cargar(string ruta)
        {
            BitmapFrame f;
            using (var fs = File.OpenRead(ruta)) f = BitmapFrame.Create(fs, BitmapCreateOptions.PreservePixelFormat, BitmapCacheOption.OnLoad);
            int giro = 0;
            try
            {
                if (f.Metadata is BitmapMetadata md && md.GetQuery("/app1/ifd/{ushort=274}") is ushort o)
                    giro = o == 6 ? 90 : o == 3 ? 180 : o == 8 ? 270 : 0;
            }
            catch { }
            BitmapSource img = f;
            if (giro != 0) img = new TransformedBitmap(img, new RotateTransform(giro));
            return img;
        }

        // 640x480 como el dibujo original: tarjeta con esquinas redondeadas, la foto llena todo (se recorta al centro)
        static BitmapSource Componer(BitmapSource foto)
        {
            const int W = 640, H = 480;
            var area = new Rect(10, 10, W - 20, H - 20);
            double esc = Math.Max(area.Width / foto.PixelWidth, area.Height / foto.PixelHeight);
            double w = foto.PixelWidth * esc, h = foto.PixelHeight * esc;
            var dv = new DrawingVisual();
            using (var dc = dv.RenderOpen())
            {
                dc.PushClip(new RectangleGeometry(area, 40, 40));
                dc.DrawImage(foto, new Rect(area.X + (area.Width - w) / 2, area.Y + (area.Height - h) / 2, w, h));
                dc.Pop();
            }
            var r = new RenderTargetBitmap(W, H, 96, 96, PixelFormats.Pbgra32);
            RenderOptions.SetBitmapScalingMode(dv, BitmapScalingMode.HighQuality);
            r.Render(dv); r.Freeze();
            return r;
        }

        void GuardarFoto()
        {
            if (raiz == null || fotoDe == null || fotoLista == null) return;
            string? tema = Nombres.DirTema(raiz, fotoDe.Sistema);
            if (tema == null) return;
            try
            {
                string destino = Path.Combine(tema, "system.png"), original = Path.Combine(tema, "system-original.png");
                if (File.Exists(destino) && !File.Exists(original)) File.Copy(destino, original);   // el dibujo de MaximotOS, una sola vez
                var enc = new PngBitmapEncoder(); enc.Frames.Add(BitmapFrame.Create(fotoLista));
                string tmp = destino + ".maxicarga-tmp";
                using (var fs = new FileStream(tmp, FileMode.Create)) enc.Save(fs);
                File.Copy(tmp, destino, true); File.Delete(tmp);
                RefrescarTarjeta(fotoDe);
                X<Grid>("PanelFoto").Visibility = Visibility.Collapsed;
                MessageBox.Show($"¡Listo! La foto de \"{fotoDe.Nombre}\" ya está en la memoria.\nSale en el menú la próxima vez que prendas la consola.", "MaxiCarga", MessageBoxButton.OK, MessageBoxImage.Information);
            }
            catch (Exception ex) { X<TextBlock>("TextoFoto").Text = "No pude guardarla: " + ex.Message; }
        }

        void RestaurarFoto()
        {
            if (raiz == null || fotoDe == null) return;
            string? tema = Nombres.DirTema(raiz, fotoDe.Sistema);
            if (tema == null) return;
            string original = Path.Combine(tema, "system-original.png");
            if (!File.Exists(original)) return;
            try
            {
                File.Copy(original, Path.Combine(tema, "system.png"), true);
                RefrescarTarjeta(fotoDe);
                X<Grid>("PanelFoto").Visibility = Visibility.Collapsed;
            }
            catch (Exception ex) { X<TextBlock>("TextoFoto").Text = "No pude regresarla: " + ex.Message; }
        }

        public static void ProbarFoto(string entrada, string salida)
        {
            var enc = new PngBitmapEncoder(); enc.Frames.Add(BitmapFrame.Create(Componer(Cargar(entrada))));
            using (var fs = new FileStream(salida, FileMode.Create)) enc.Save(fs);
        }

        void RefrescarTarjeta(TarjetaConsola t)
        {
            int i = tarjetas.IndexOf(t);
            if (i >= 0) { tarjetas.RemoveAt(i); tarjetas.Insert(i, t); }   // se vuelve a dibujar con la foto nueva
        }
    }
}
