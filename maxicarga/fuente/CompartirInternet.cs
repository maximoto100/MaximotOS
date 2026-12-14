// "Compartir internet con mi consola": va en la unidad MAXIMOTOS que la consola muestra al conectarla
// por el puerto OTG (y MaxiCarga lo usa también). No se instala.
//  1) Busca la consola MaximotOS conectada por cable (USB 1D6B:0104, red RNDIS).
//  2) Pregunta "¿Quieres compartir internet con esta consola?".
//  3) Si sí: pide permiso de administrador (Windows lo exige) y activa "Compartir conexión a internet"
//     de la conexión que tiene internet hacia la consola.
//  4) Al desconectar el cable (o con el botón) lo desactiva y deja la PC como estaba.
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.Linq;
using System.Net.NetworkInformation;
using System.Windows.Forms;

static class CompartirInternet
{
    const string Titulo = "Compartir internet con mi consola";

    [STAThread]
    static int Main(string[] args)
    {
        Application.EnableVisualStyles();
        if (args.Contains("--revisar"))   // solo lee (no cambia nada): para revisar que Windows contesta
        {
            var sb = new System.Text.StringBuilder();
            try { foreach (var (g, n, cfg) in Conexiones()) sb.AppendLine($"{n} {g} compartida={(bool)cfg.SharingEnabled} tipo={(int)cfg.SharingConnectionType}"); }
            catch (Exception ex) { sb.AppendLine("ERROR " + ex.Message); }
            var c0 = BuscarConsola(); sb.AppendLine("consola: " + (c0 == null ? "no" : c0.Nombre + " " + c0.Guid + " " + c0.Huella));
            sb.AppendLine("internet: " + (BuscarInternet(c0?.Guid ?? "")?.Name ?? "no"));
            System.IO.File.WriteAllText(System.IO.Path.Combine(System.IO.Path.GetTempPath(), "compartir-revisar.txt"), sb.ToString());
            return 0;
        }
        var consola = BuscarConsola();
        if (consola == null)
        {
            MessageBox.Show("No encuentro la consola MaximotOS conectada por cable.\n\nConéctala a esta computadora por el puerto OTG (no el DC) con la consola prendida, espera unos segundos y vuelve a abrir este programa.",
                Titulo, MessageBoxButtons.OK, MessageBoxIcon.Information);
            return 1;
        }
        bool activar = args.Contains("--activar");
        if (!activar)
        {
            var r = MessageBox.Show($"¿Quieres compartir internet con esta consola?\n\nConsola MaximotOS · {consola.Huella}\n\nAsí puede jugar en línea. Al desconectar el cable se deja de compartir solo.\nWindows te va a pedir permiso de administrador.",
                Titulo, MessageBoxButtons.YesNo, MessageBoxIcon.Question);
            if (r != DialogResult.Yes) return 0;
        }
        if (!EsAdmin())
        {
            try { Process.Start(new ProcessStartInfo(Application.ExecutablePath, "--activar") { Verb = "runas", UseShellExecute = true }); }
            catch { MessageBox.Show("Sin permiso de administrador Windows no deja compartir internet.", Titulo, MessageBoxButtons.OK, MessageBoxIcon.Information); }
            return 0;
        }
        Application.Run(new Ventana(consola));
        return 0;
    }

    static bool EsAdmin() =>
        new System.Security.Principal.WindowsPrincipal(System.Security.Principal.WindowsIdentity.GetCurrent())
            .IsInRole(System.Security.Principal.WindowsBuiltInRole.Administrator);

    public class Consola { public string Guid = ""; public string Nombre = ""; public string Huella = "?"; }

    public static Consola? BuscarConsola()
    {
        try
        {
            string huella = "?";
            using (var q = new System.Management.ManagementObjectSearcher("SELECT DeviceID FROM Win32_PnPEntity WHERE DeviceID LIKE '%VID_1D6B&PID_0104\\\\%'"))
                foreach (System.Management.ManagementObject m in q.Get())
                { string id = (string)m["DeviceID"]; if (!id.Contains("&MI_")) huella = id.Substring(id.LastIndexOf('\\') + 1); }
            using (var q = new System.Management.ManagementObjectSearcher("SELECT GUID, NetConnectionID, PNPDeviceID FROM Win32_NetworkAdapter WHERE PNPDeviceID LIKE '%VID_1D6B&PID_0104%'"))
                foreach (System.Management.ManagementObject m in q.Get())
                    if (m["GUID"] is string g && g != "")
                        return new Consola { Guid = g, Nombre = m["NetConnectionID"] as string ?? "", Huella = huella };
        }
        catch { }
        return null;
    }

    // La conexión que tiene internet: activa, con puerta de enlace, que no sea la consola ni algo virtual.
    static NetworkInterface? BuscarInternet(string guidConsola)
    {
        string[] virtuales = { "Hyper-V", "VirtualBox", "VMware", "TAP", "Loopback", "vEthernet", "WSL", "Bluetooth" };
        return NetworkInterface.GetAllNetworkInterfaces()
            .Where(n => n.OperationalStatus == OperationalStatus.Up && !string.Equals(n.Id, guidConsola, StringComparison.OrdinalIgnoreCase)
                && (n.NetworkInterfaceType == NetworkInterfaceType.Ethernet || n.NetworkInterfaceType == NetworkInterfaceType.Wireless80211 || n.NetworkInterfaceType == NetworkInterfaceType.GigabitEthernet)
                && !virtuales.Any(v => n.Description.IndexOf(v, StringComparison.OrdinalIgnoreCase) >= 0 || n.Name.IndexOf(v, StringComparison.OrdinalIgnoreCase) >= 0)
                && n.GetIPProperties().GatewayAddresses.Any(g => g.Address.AddressFamily == System.Net.Sockets.AddressFamily.InterNetwork && !g.Address.ToString().StartsWith("0.")))
            .OrderByDescending(n => n.Speed).FirstOrDefault();
    }

    // ---- "Compartir conexión a internet" de Windows (HNetCfg)
    class Compartido { public string Guid = ""; public int Tipo; }

    static dynamic Mgr() => Activator.CreateInstance(Type.GetTypeFromProgID("HNetCfg.HNetShare")!)!;

    static List<(string guid, string nombre, dynamic cfg)> Conexiones()
    {
        var l = new List<(string, string, dynamic)>();
        dynamic m = Mgr();
        foreach (dynamic c in m.EnumEveryConnection)
        {
            dynamic p = m.NetConnectionProps[c];
            l.Add(((string)p.Guid, (string)p.Name, m.INetSharingConfigurationForINetConnection[c]));
        }
        return l;
    }

    class Ventana : Form
    {
        readonly Consola consola;
        readonly Label texto = new Label { AutoSize = false, Dock = DockStyle.Fill, Font = new Font("Segoe UI", 11f), Padding = new Padding(16) };
        readonly Timer reloj = new Timer { Interval = 2000 };
        readonly List<Compartido> antes = new List<Compartido>();
        bool activo;

        public Ventana(Consola c)
        {
            consola = c;
            Text = Titulo; Width = 480; Height = 230; FormBorderStyle = FormBorderStyle.FixedDialog; MaximizeBox = false;
            StartPosition = FormStartPosition.CenterScreen; TopMost = true;
            try { Icon = Icon.ExtractAssociatedIcon(Application.ExecutablePath); } catch { }
            var boton = new Button { Text = "Dejar de compartir", Dock = DockStyle.Bottom, Height = 40, Font = new Font("Segoe UI", 10f) };
            boton.Click += (s, e) => Close();
            Controls.Add(texto); Controls.Add(boton);
            Shown += (s, e) => Activar();
            reloj.Tick += (s, e) => { if (BuscarConsola() == null) { texto.Text = "La consola se desconectó. Dejando de compartir…"; Close(); } };
            FormClosing += (s, e) => Desactivar();
        }

        void Activar()
        {
            try
            {
                var inet = BuscarInternet(consola.Guid);
                if (inet == null) { texto.Text = "Esta computadora no tiene internet ahorita (no encontré una conexión con internet)."; return; }
                var todas = Conexiones();
                foreach (var (g, n, cfg) in todas)
                    if ((bool)cfg.SharingEnabled) antes.Add(new Compartido { Guid = g, Tipo = (int)cfg.SharingConnectionType });
                // Si ya se compartía con otra cosa, preguntar antes de cambiarlo
                bool otra = antes.Any(a => !string.Equals(a.Guid, inet.Id, StringComparison.OrdinalIgnoreCase) && !string.Equals(a.Guid, consola.Guid, StringComparison.OrdinalIgnoreCase));
                if (otra && MessageBox.Show("Esta computadora ya comparte internet con otro aparato. Para la consola hay que cambiarlo (al terminar lo regreso como estaba).\n\n¿Lo cambio?",
                        Titulo, MessageBoxButtons.YesNo, MessageBoxIcon.Question) != DialogResult.Yes) { Close(); return; }
                foreach (var (g, n, cfg) in todas) if ((bool)cfg.SharingEnabled) cfg.DisableSharing();
                todas.First(x => string.Equals(x.guid, inet.Id, StringComparison.OrdinalIgnoreCase)).cfg.EnableSharing(0);       // pública: la que tiene internet
                todas.First(x => string.Equals(x.guid, consola.Guid, StringComparison.OrdinalIgnoreCase)).cfg.EnableSharing(1);  // privada: la consola
                activo = true;
                texto.Text = $"✓ Compartiendo el internet de \"{inet.Name}\" con tu consola ({consola.Huella}).\n\nYa puedes jugar en línea. Se deja de compartir solo al desconectar el cable.";
                reloj.Start();
            }
            catch (Exception ex) { texto.Text = "Windows no dejó compartir internet:\n" + ex.Message; }
        }

        void Desactivar()
        {
            reloj.Stop();
            if (!activo) return;
            activo = false;
            try
            {
                var todas = Conexiones();
                foreach (var (g, n, cfg) in todas) if ((bool)cfg.SharingEnabled) cfg.DisableSharing();
                foreach (var a in antes)   // regresa lo que ya estaba compartido antes
                    todas.FirstOrDefault(x => string.Equals(x.guid, a.Guid, StringComparison.OrdinalIgnoreCase)).cfg?.EnableSharing(a.Tipo);
            }
            catch { }
        }
    }
}
