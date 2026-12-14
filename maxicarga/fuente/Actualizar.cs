// Actualizaciones por el cable: MaxiCarga le manda a la consola paquetes FIRMADOS (zip con instalar.sh + archivos).
// - La clave privada se crea una vez y se guarda cifrada con la cuenta de Windows (%APPDATA%\MaxiCarga). Nunca sale de la PC.
// - La consola solo tiene la clave pública: verifica la firma y si no es válida no abre ni ejecuta nada.
// - Automático: cada carpeta de "actualizaciones\" (junto a MaxiCarga.exe) que la consola no tenga se le manda
//   en cuanto se conecta por cable. También a mano:  MaxiCarga.exe --enviar <carpeta> [resultado.txt]
using System;
using System.Collections.Generic;
using System.IO;
using System.IO.Compression;
using System.Linq;
using System.Security.Cryptography;
using System.Text;
using System.Threading.Tasks;

namespace MaxiCarga
{
    static class Clave
    {
        static string Ruta => Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "MaxiCarga", "clave-actualizaciones.dat");

        static RSA Cargar()
        {
            var rsa = new RSACng(2048);
            if (File.Exists(Ruta))
                rsa.FromXmlString(Encoding.UTF8.GetString(ProtectedData.Unprotect(File.ReadAllBytes(Ruta), null, DataProtectionScope.CurrentUser)));
            else
            {
                Directory.CreateDirectory(Path.GetDirectoryName(Ruta)!);
                File.WriteAllBytes(Ruta, ProtectedData.Protect(Encoding.UTF8.GetBytes(rsa.ToXmlString(true)), null, DataProtectionScope.CurrentUser));
            }
            return rsa;
        }

        public static string Firmar(byte[] datos)
        {
            using (var rsa = Cargar())
                return Convert.ToBase64String(rsa.SignData(datos, HashAlgorithmName.SHA256, RSASignaturePadding.Pkcs1));
        }

        // {"n":"hex","e":"hex"}: la consola la usa para verificar
        public static string PublicaJson()
        {
            using (var rsa = Cargar())
            {
                var p = rsa.ExportParameters(false);
                string Hex(byte[] b) => BitConverter.ToString(b).Replace("-", "").ToLowerInvariant();
                return "{\"n\":\"" + Hex(p.Modulus!) + "\",\"e\":\"" + Hex(p.Exponent!) + "\"}";
            }
        }

        // Deja la clave pública donde la toman las tareas (tareas\modo-pc) para instalarla en la consola
        public static void Publicar()
        {
            try
            {
                string d = Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "tareas", "modo-pc");
                if (!Directory.Exists(d)) return;
                string f = Path.Combine(d, "maximot-clave.json"), j = PublicaJson();
                if (!File.Exists(f) || File.ReadAllText(f) != j) File.WriteAllText(f, j, new UTF8Encoding(false));
            }
            catch { }
        }
    }

    // La memoria de la consola por la red del cable (carpeta compartida "roms" de la consola).
    // Windows ya no acepta carpetas de invitado, así que MaxiCarga crea una contraseña aleatoria SOLO para
    // la consola (nadie la escribe), la guarda cifrada con la cuenta de Windows y se la pasa a la consola
    // por el canal firmado. Este kernel no trae "memoria USB" (mass_storage): por eso es por red.
    static class MemoriaRed
    {
        static string Ruta => Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "MaxiCarga", "consola-red.dat");
        public static string? Letra;   // la unidad que abrió MaxiCarga (p. ej. "M:\")

        static string Contrasena()
        {
            if (File.Exists(Ruta))
                return Encoding.UTF8.GetString(ProtectedData.Unprotect(File.ReadAllBytes(Ruta), null, DataProtectionScope.CurrentUser));
            const string abc = "ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789";
            var b = new byte[24]; using (var g = RandomNumberGenerator.Create()) g.GetBytes(b);
            string p = new string(b.Select(x => abc[x % abc.Length]).ToArray());
            Directory.CreateDirectory(Path.GetDirectoryName(Ruta)!);
            File.WriteAllBytes(Ruta, ProtectedData.Protect(Encoding.UTF8.GetBytes(p), null, DataProtectionScope.CurrentUser));
            return p;
        }

        // Paquete que pone la contraseña en la consola (siempre igual para la misma contraseña: se instala una vez)
        public static string? AsegurarEnConsola()
        {
            string d = Path.Combine(Path.GetTempPath(), "maxicarga-red");
            Directory.CreateDirectory(d);
            string sh = "#!/bin/bash\n# MaximotOS: acceso a la memoria por la red del cable para MaxiCarga (usuario ark, contraseña de MaxiCarga)\n" +
                        "printf '%s\\n%s\\n' '" + Contrasena() + "' '" + Contrasena() + "' | smbpasswd -a -s ark >/dev/null && echo 'acceso por red listo'\n" +
                        "systemctl restart smbd\n";
            File.WriteAllText(Path.Combine(d, "instalar.sh"), sh, new UTF8Encoding(false));
            try
            {
                byte[] zip = Actualizar.Empacar(d);
                if (Actualizar.Hechas().Contains(Actualizar.Sha(zip))) return null;
                var (ok, texto) = Actualizar.Enviar(zip);
                return ok ? "✓ acceso a la memoria por cable" : "✗ acceso por cable: " + texto;
            }
            finally { try { Directory.Delete(d, true); } catch { } }
        }

        [System.Runtime.InteropServices.StructLayout(System.Runtime.InteropServices.LayoutKind.Sequential, CharSet = System.Runtime.InteropServices.CharSet.Unicode)]
        class NETRESOURCE { public int dwScope, dwType = 1, dwDisplayType, dwUsage; public string? lpLocalName, lpRemoteName, lpComment, lpProvider; }
        [System.Runtime.InteropServices.DllImport("mpr.dll", CharSet = System.Runtime.InteropServices.CharSet.Unicode)]
        static extern int WNetAddConnection2(NETRESOURCE r, string pass, string user, int flags);
        [System.Runtime.InteropServices.DllImport("mpr.dll", CharSet = System.Runtime.InteropServices.CharSet.Unicode)]
        static extern int WNetCancelConnection2(string name, int flags, bool force);

        // Abre \\consola\roms como una letra libre (de la Z hacia atrás). Devuelve la letra o un error.
        public static (string? letra, string error) Abrir()
        {
            AsegurarEnConsola();
            var usadas = DriveInfo.GetDrives().Select(x => char.ToUpperInvariant(x.Name[0])).ToHashSet();
            char l = "ZYXWVUTSRQPONM".FirstOrDefault(c => !usadas.Contains(c));
            if (l == '\0') return (null, "no hay letras libres");
            string err = "";
            foreach (var ip in Cable.Ips())
            {
                int r = WNetAddConnection2(new NETRESOURCE { lpLocalName = l + ":", lpRemoteName = $"\\\\{ip}\\roms" }, Contrasena(), "ark", 0);
                if (r == 0) { Letra = l + ":\\"; return (Letra, ""); }
                err = new System.ComponentModel.Win32Exception(r).Message;
            }
            return (null, err);
        }

        public static void Cerrar()
        {
            if (Letra == null) return;
            WNetCancelConnection2(Letra.TrimEnd('\\'), 0, true);
            Letra = null;
        }

        public static bool EsRed(string? raiz) => raiz != null && Letra != null && string.Equals(raiz, Letra, StringComparison.OrdinalIgnoreCase);
    }

    static class Actualizar
    {
        public static string Carpeta => Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "actualizaciones");

        // Zip siempre igual para los mismos archivos (orden y fecha fijos), así su huella sha256 no cambia
        public static byte[] Empacar(string dir)
        {
            using (var ms = new MemoryStream())
            {
                using (var z = new ZipArchive(ms, ZipArchiveMode.Create, true))
                    foreach (var f in Directory.GetFiles(dir, "*", SearchOption.AllDirectories).OrderBy(x => x, StringComparer.Ordinal))
                    {
                        string rel = f.Substring(dir.TrimEnd('\\').Length + 1).Replace('\\', '/');
                        var e = z.CreateEntry(rel, CompressionLevel.Optimal);
                        e.LastWriteTime = new DateTimeOffset(2025, 1, 1, 0, 0, 0, TimeSpan.Zero);
                        byte[] b = File.ReadAllBytes(f);
                        if (rel.EndsWith(".sh") || rel.EndsWith(".py")) b = Encoding.UTF8.GetBytes(Encoding.UTF8.GetString(b).Replace("\r\n", "\n"));
                        using (var s = e.Open()) s.Write(b, 0, b.Length);
                    }
                return ms.ToArray();
            }
        }

        public static string Sha(byte[] b) { using (var h = SHA256.Create()) return BitConverter.ToString(h.ComputeHash(b)).Replace("-", "").ToLowerInvariant(); }

        public static (bool ok, string texto) Enviar(byte[] zip)
        {
            string firma = Clave.Firmar(zip);
            foreach (var ip in Cable.Ips())
            {
                try
                {
                    var req = (System.Net.HttpWebRequest)System.Net.WebRequest.Create($"http://{ip}:8777/tarea");
                    req.Method = "POST"; req.Proxy = null; req.Timeout = 1800000; req.ReadWriteTimeout = 1800000;
                    req.ContentType = "application/zip"; req.ContentLength = zip.Length; req.Headers["X-Firma"] = firma;
                    using (var s = req.GetRequestStream()) s.Write(zip, 0, zip.Length);
                    try
                    {
                        using (var r = req.GetResponse()) using (var sr = new StreamReader(r.GetResponseStream()!)) return (true, sr.ReadToEnd());
                    }
                    catch (System.Net.WebException wex) when (wex.Response != null)
                    {
                        using (var sr = new StreamReader(wex.Response.GetResponseStream()!)) return (false, sr.ReadToEnd());
                    }
                }
                catch (System.Net.WebException) { }
            }
            return (false, "la consola no contestó por el cable");
        }

        public static List<string> Hechas()
        {
            foreach (var ip in Cable.Ips())
                try
                {
                    var req = (System.Net.HttpWebRequest)System.Net.WebRequest.Create($"http://{ip}:8777/hechas.json");
                    req.Timeout = 2000; req.Proxy = null;
                    using (var r = req.GetResponse()) using (var sr = new StreamReader(r.GetResponseStream()!))
                        return new System.Web.Script.Serialization.JavaScriptSerializer().Deserialize<List<string>>(sr.ReadToEnd()) ?? new List<string>();
                }
                catch { }
            return new List<string>();
        }

        // Manda las actualizaciones que la consola todavía no tiene. Devuelve un resumen corto.
        public static string EnviarPendientes()
        {
            var res = new List<string>();
            try { var r = MemoriaRed.AsegurarEnConsola(); if (r != null) res.Add(r); } catch { }
            if (!Directory.Exists(Carpeta)) return string.Join("  ", res);
            var hechas = Hechas();
            foreach (var d in Directory.GetDirectories(Carpeta).OrderBy(x => x, StringComparer.Ordinal))
            {
                if (!File.Exists(Path.Combine(d, "instalar.sh"))) continue;
                byte[] zip = Empacar(d);
                if (hechas.Contains(Sha(zip))) continue;
                var (ok, texto) = Enviar(zip);
                string nombre = Path.GetFileName(d);
                Registrar(nombre, ok, texto);
                res.Add((ok ? "✓ " : "✗ ") + nombre);
            }
            return string.Join("  ", res);
        }

        static void Registrar(string nombre, bool ok, string texto)
        {
            try
            {
                Directory.CreateDirectory(Reporte.Carpeta);
                File.AppendAllText(Path.Combine(Reporte.Carpeta, "actualizaciones-por-cable.txt"),
                    $"== {DateTime.Now:yyyy-MM-dd HH:mm:ss} {nombre} {(ok ? "OK" : "FALLÓ")}\n{texto}\n\n");
            }
            catch { }
        }

        // MaxiCarga.exe --enviar <carpeta> [resultado.txt]
        public static int Linea(string[] args)
        {
            string salida = args.Length > 2 ? args[2] : Path.Combine(Path.GetTempPath(), "maxicarga-enviar.txt");
            try
            {
                byte[] zip = Empacar(Path.GetFullPath(args[1]));
                var (ok, texto) = Enviar(zip);
                Registrar(Path.GetFileName(args[1].TrimEnd('\\')), ok, texto);
                File.WriteAllText(salida, (ok ? "OK\n" : "FALLÓ\n") + texto);
                return ok ? 0 : 1;
            }
            catch (Exception ex) { File.WriteAllText(salida, "FALLÓ\n" + ex); return 2; }
        }
    }
}
