using System;
using System.Collections.Generic;
using System.ComponentModel;
using System.Diagnostics;
using System.IO;
using System.Runtime.InteropServices;
using System.Security.Cryptography;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading;
using System.Threading.Tasks;
using Microsoft.Win32;
using Microsoft.Win32.SafeHandles;

namespace RanitaxInstaller
{
    public sealed class ProcResult
    {
        public int ExitCode;
        public string StdOut;
        public string StdErr;
        public bool TimedOut;
    }

    public static class IsoOps
    {
        private const string PowerRegPath = @"HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Control\Session Manager\Power";
        private const string HiberbootValueName = "HiberbootEnabled";
        private const string HiberbootBackupFile = "ranitax-hiberboot-orig.txt";

        public static string SystemExe(string name)
        {
            string sys = Environment.GetFolderPath(Environment.SpecialFolder.System);
            string full = Path.Combine(sys, name);
            return File.Exists(full) ? full : name;
        }

        public static Task<ProcResult> RunProcessWithTimeoutAsync(
            string fileName,
            string arguments,
            int timeoutMs,
            Action<string> onLog,
            CancellationToken ct)
        {
            return Task.Factory.StartNew(delegate()
            {
                StringBuilder outSb = new StringBuilder();
                StringBuilder errSb = new StringBuilder();

                ProcessStartInfo psi = new ProcessStartInfo
                {
                    FileName = fileName,
                    Arguments = arguments,
                    UseShellExecute = false,
                    RedirectStandardInput = true,
                    RedirectStandardOutput = true,
                    RedirectStandardError = true,
                    CreateNoWindow = true
                };

                using (Process proc = new Process())
                {
                    proc.StartInfo = psi;
                    proc.OutputDataReceived += delegate(object s, DataReceivedEventArgs e)
                    {
                        if (e.Data == null) return;
                        lock (outSb) { outSb.AppendLine(e.Data); }
                        if (onLog != null && e.Data.Trim().Length > 0) onLog(e.Data);
                    };
                    proc.ErrorDataReceived += delegate(object s, DataReceivedEventArgs e)
                    {
                        if (e.Data == null) return;
                        lock (errSb) { errSb.AppendLine(e.Data); }
                        if (onLog != null && e.Data.Trim().Length > 0) onLog(e.Data);
                    };

                    proc.Start();
                    try { proc.StandardInput.Close(); } catch { }
                    proc.BeginOutputReadLine();
                    proc.BeginErrorReadLine();

                    int waited = 0;
                    const int slice = 200;
                    while (!proc.WaitForExit(slice))
                    {
                        waited += slice;
                        if (ct.IsCancellationRequested || waited >= timeoutMs)
                        {
                            try { proc.Kill(); } catch { }
                            proc.WaitForExit(1500);
                            return new ProcResult
                            {
                                ExitCode = -1,
                                StdOut = outSb.ToString(),
                                StdErr = errSb.ToString(),
                                TimedOut = !ct.IsCancellationRequested
                            };
                        }
                    }

                    proc.WaitForExit();
                    return new ProcResult
                    {
                        ExitCode = proc.ExitCode,
                        StdOut = outSb.ToString(),
                        StdErr = errSb.ToString(),
                        TimedOut = false
                    };
                }
            }, ct);
        }

        public static Task<string> ComputeSha256Async(string isoPath, Action<double> onProgress, CancellationToken ct)
        {
            return Task.Factory.StartNew(delegate()
            {
                byte[] buffer = new byte[4 * 1024 * 1024];
                using (SHA256 sha = SHA256.Create())
                using (FileStream fs = new FileStream(isoPath, FileMode.Open, FileAccess.Read, FileShare.Read, buffer.Length))
                {
                    long total = fs.Length;
                    long done = 0;
                    int read;
                    while ((read = fs.Read(buffer, 0, buffer.Length)) > 0)
                    {
                        ct.ThrowIfCancellationRequested();
                        sha.TransformBlock(buffer, 0, read, null, 0);
                        done += read;
                        if (onProgress != null && total > 0)
                            onProgress((double)done * 100.0 / total);
                    }
                    sha.TransformFinalBlock(new byte[0], 0, 0);
                    StringBuilder hex = new StringBuilder(64);
                    foreach (byte b in sha.Hash)
                        hex.Append(b.ToString("x2"));
                    return hex.ToString();
                }
            }, ct);
        }

        public static async Task<string> ValidateIsoAsync(string isoPath, Action<string> onLog, CancellationToken ct)
        {
            if (string.IsNullOrEmpty(isoPath) || !File.Exists(isoPath))
                return "El archivo ISO no existe.";

            string tarExe = SystemExe("tar.exe");
            ProcResult res = await RunProcessWithTimeoutAsync(tarExe, "-tvf \"" + isoPath + "\"", 20000, null, ct);
            if (res.TimedOut)
                return "La verificación de la ISO superó el tiempo límite.";
            if (res.ExitCode != 0)
                return "No se pudo leer la ISO con tar.exe (archivo dañado o formato incompatible).";

            bool hasSfs = false;
            bool hasKernel = false;
            bool hasEfi = false;
            long sfsSize = 0;

            string[] lines = res.StdOut.Split(new[] { '\r', '\n' }, StringSplitOptions.RemoveEmptyEntries);
            foreach (string line in lines)
            {
                if (line.IndexOf("ranitax/x86_64/airootfs.sfs", StringComparison.OrdinalIgnoreCase) >= 0)
                {
                    hasSfs = true;
                    Match m = Regex.Match(line, @"\s(\d+)\s+\S+\s+\d+\s+[\d:]+\s+ranitax/x86_64/airootfs\.sfs", RegexOptions.IgnoreCase);
                    if (m.Success) long.TryParse(m.Groups[1].Value, out sfsSize);
                }
                if (line.IndexOf("ranitax/boot/x86_64/vmlinuz-linux-cachyos", StringComparison.OrdinalIgnoreCase) >= 0)
                    hasKernel = true;
                if (line.IndexOf("EFI/BOOT/BOOTx64.EFI", StringComparison.OrdinalIgnoreCase) >= 0)
                    hasEfi = true;
            }

            if (!hasSfs || !hasKernel || !hasEfi)
                return "Esta ISO no contiene la estructura válida de RanitaxOS (faltan ranitax/x86_64/airootfs.sfs, kernel o BOOTx64.EFI).";
            if (sfsSize == 0)
                return "No se pudo leer el tamaño de airootfs.sfs dentro de la ISO (archivo dañado o formato incompatible).";
            if (sfsSize >= 4294967295L)
                return "El archivo airootfs.sfs supera 4 GiB y no cabe en FAT32; usa el modo de pendrive USB.";

            if (onLog != null)
            {
                double sfsGb = sfsSize / (1024.0 * 1024.0 * 1024.0);
                onLog(string.Format("ISO válida de RanitaxOS (airootfs.sfs: {0:0.00} GiB, compatible con FAT32).", sfsGb));
            }
            return "";
        }

        public static bool IsIsoOnUsb(string isoPath, UsbDriveInfo usb)
        {
            if (usb == null || string.IsNullOrEmpty(isoPath) || string.IsNullOrEmpty(usb.DriveLetters)) return false;
            try
            {
                string root = Path.GetPathRoot(Path.GetFullPath(isoPath));
                if (string.IsNullOrEmpty(root) || root.Length < 2 || root[1] != ':') return false;
                string letter = char.ToUpperInvariant(root[0]) + ":";
                foreach (string part in usb.DriveLetters.Split(','))
                    if (string.Equals(part.Trim(), letter, StringComparison.OrdinalIgnoreCase)) return true;
            }
            catch { }
            return false;
        }

        private static string FindVolumeByLabel(string label)
        {
            try
            {
                foreach (DriveInfo d in DriveInfo.GetDrives())
                {
                    if (d.IsReady && string.Equals(d.VolumeLabel, label, StringComparison.OrdinalIgnoreCase))
                        return d.Name.Substring(0, 1).ToUpperInvariant();
                }
            }
            catch { }
            return null;
        }

        public static Task WriteIsoToUsbAsync(
            string isoPath,
            UsbDriveInfo usb,
            Action<double, string> onProgress,
            Action<string> onLog,
            CancellationToken ct)
        {
            return Task.Factory.StartNew(delegate()
            {
                if (!NativeWin32.IsAdministrator())
                    throw new InvalidOperationException("Se requieren permisos de administrador para escribir el pendrive.");

                FileInfo fi = new FileInfo(isoPath);
                if (!fi.Exists)
                    throw new FileNotFoundException("No se encontró la ISO.", isoPath);
                if ((ulong)fi.Length > usb.SizeBytes)
                    throw new InvalidOperationException("La ISO es más grande que el pendrive seleccionado.");
                if (IsIsoOnUsb(isoPath, usb))
                    throw new InvalidOperationException("La ISO está guardada en el mismo pendrive que se va a borrar. Cópiala primero a tu PC.");

                List<SafeFileHandle> lockedVolumes = new List<SafeFileHandle>();
                try
                {
                    if (!string.IsNullOrEmpty(usb.DriveLetters))
                    {
                        foreach (string part in usb.DriveLetters.Split(','))
                        {
                            string l = part.Trim().Replace(":", "");
                            if (l.Length == 1)
                            {
                                if (onLog != null) onLog("Desmontando volumen " + l + ": para escritura directa…");
                                SafeFileHandle vh = NativeWin32.LockAndDismountVolume(l);
                                if (vh != null) lockedVolumes.Add(vh);
                            }
                        }
                    }

                    using (SafeFileHandle diskHandle = NativeWin32.OpenPhysicalDiskForWrite(usb.DiskNumber))
                    {
                        if (diskHandle.IsInvalid)
                            throw new Win32Exception(Marshal.GetLastWin32Error(), "No se pudo abrir el dispositivo USB para escritura.");

                        const int chunkSize = 1024 * 1024;
                        byte[] buf = new byte[chunkSize];
                        long total = fi.Length;
                        long written = 0;
                        Stopwatch sw = Stopwatch.StartNew();

                        using (FileStream src = new FileStream(isoPath, FileMode.Open, FileAccess.Read, FileShare.Read, chunkSize))
                        using (FileStream dst = new FileStream(diskHandle, FileAccess.Write, chunkSize, false))
                        {
                            int read;
                            while ((read = src.Read(buf, 0, chunkSize)) > 0)
                            {
                                ct.ThrowIfCancellationRequested();
                                int toWrite = read;
                                if ((toWrite % 512) != 0)
                                {
                                    int padded = ((toWrite + 511) / 512) * 512;
                                    Array.Clear(buf, toWrite, padded - toWrite);
                                    toWrite = padded;
                                }
                                dst.Write(buf, 0, toWrite);
                                written += read;
                                if (onProgress != null && total > 0)
                                {
                                    double pct = (double)written * 100.0 / total;
                                    double mbps = sw.Elapsed.TotalSeconds > 0.2 ? (written / (1024.0 * 1024.0)) / sw.Elapsed.TotalSeconds : 0;
                                    onProgress(pct, string.Format("Grabando USB… {0:0.0} % ({1:0.0} MB/s)", pct, mbps));
                                }
                            }
                            dst.Flush();
                        }
                    }
                    if (onLog != null) onLog("USB grabado y vaciado a disco correctamente.");
                }
                finally
                {
                    foreach (SafeFileHandle h in lockedVolumes)
                    {
                        try { h.Dispose(); } catch { }
                    }
                }
            }, ct);
        }

        private static string FindFreeDriveLetter()
        {
            HashSet<char> used = new HashSet<char>();
            foreach (DriveInfo d in DriveInfo.GetDrives())
            {
                if (!string.IsNullOrEmpty(d.Name))
                    used.Add(char.ToUpperInvariant(d.Name[0]));
            }
            for (char c = 'R'; c <= 'Z'; c++)
            {
                if (!used.Contains(c)) return c.ToString();
            }
            for (char c = 'M'; c >= 'E'; c--)
            {
                if (!used.Contains(c)) return c.ToString();
            }
            throw new InvalidOperationException("No hay ninguna letra de unidad libre para crear la partición temporal.");
        }

        public static async Task<string> PrepareNoUsbBootAsync(
            string isoPath,
            bool disableFastStartup,
            Action<string> onStep,
            Action<double> onProgress,
            Action<string> onLog,
            CancellationToken ct)
        {
            if (!NativeWin32.IsAdministrator())
                throw new InvalidOperationException("Se requieren permisos de administrador.");
            if (NativeWin32.ReadSecureBootEnabled() == true)
                throw new InvalidOperationException("Secure Boot está activo. Desactívalo en BIOS/UEFI antes de preparar el arranque sin USB (de lo contrario el equipo volverá a Windows sin abrir el instalador).");
            string existing = FindVolumeByLabel("RANITAXBOOT");
            if (existing != null)
                throw new InvalidOperationException("Ya existe la partición RANITAXBOOT en " + existing + ":. Reinicia para instalar o límpiala antes de prepararla de nuevo.");

            if (onStep != null) onStep("Verificando compatibilidad de la ISO…");
            if (onProgress != null) onProgress(5);
            string err = await ValidateIsoAsync(isoPath, onLog, ct);
            if (!string.IsNullOrEmpty(err))
                throw new InvalidOperationException(err);

            string letter = FindFreeDriveLetter();
            if (onStep != null) onStep("Reduciendo C: y creando partición temporal FAT32…");
            if (onProgress != null) onProgress(15);

            ulong beforeTotal;
            bool hasBefore = NativeWin32.TryGetCDriveTotalBytes(out beforeTotal);

            string shrinkScript = Path.Combine(Path.GetTempPath(), "ranitax-shrink.txt");
            File.WriteAllText(shrinkScript, string.Join("\r\n", new[]
            {
                "select volume C",
                "shrink desired=5500 minimum=5120",
                "exit"
            }), Encoding.ASCII);

            try
            {
                ProcResult shrinkRes = await RunProcessWithTimeoutAsync(SystemExe("diskpart.exe"), "/s \"" + shrinkScript + "\"", 180000, onLog, ct);
                if (shrinkRes.TimedOut || shrinkRes.ExitCode != 0)
                {
                    throw new InvalidOperationException(
                        "No se pudo reducir espacio en C: (diskpart código " + shrinkRes.ExitCode + "). " +
                        "Si tu disco está muy fragmentado o bloqueado, usa el modo «Grabar en pendrive USB».");
                }
            }
            finally
            {
                try { File.Delete(shrinkScript); } catch { }
            }

            ulong afterTotal;
            bool hasAfter = NativeWin32.TryGetCDriveTotalBytes(out afterTotal);
            long shrunkMb = (hasBefore && hasAfter && beforeTotal > afterTotal) ? (long)((beforeTotal - afterTotal) / (1024UL * 1024UL)) : 0;

            string createCmd;
            if (shrunkMb >= 5000)
            {
                long createSizeMb = Math.Min(shrunkMb - 8, 5500);
                createCmd = "create partition primary size=" + createSizeMb;
                if (onLog != null)
                    onLog(string.Format("Espacio liberado en C:: {0} MB -> partición RANITAXBOOT de {1} MB.", shrunkMb, createSizeMb));
            }
            else
            {
                createCmd = "create partition primary";
                if (onLog != null)
                    onLog("Creando partición RANITAXBOOT con el espacio liberado disponible.");
            }

            string dpScript = Path.Combine(Path.GetTempPath(), "ranitax-mkboot.txt");
            File.WriteAllText(dpScript, string.Join("\r\n", new[]
            {
                "select volume C",
                createCmd,
                "format fs=fat32 quick label=RANITAXBOOT",
                "assign letter=" + letter,
                "exit"
            }), Encoding.ASCII);

            try
            {
                ProcResult dpRes = await RunProcessWithTimeoutAsync(SystemExe("diskpart.exe"), "/s \"" + dpScript + "\"", 90000, onLog, ct);
                if (dpRes.TimedOut || dpRes.ExitCode != 0 || !Directory.Exists(letter + ":\\"))
                {
                    if (!Directory.Exists(letter + ":\\"))
                    {
                        string revertScript = Path.Combine(Path.GetTempPath(), "ranitax-revert-extend.txt");
                        try
                        {
                            File.WriteAllText(revertScript, "select volume C\r\nextend\r\nexit", Encoding.ASCII);
                            await RunProcessWithTimeoutAsync(SystemExe("diskpart.exe"), "/s \"" + revertScript + "\"", 30000, onLog, CancellationToken.None);
                        }
                        catch { }
                        finally
                        {
                            try { File.Delete(revertScript); } catch { }
                        }
                    }
                    throw new InvalidOperationException(
                        "No se pudo crear o formatear la partición temporal en C: (diskpart código " + dpRes.ExitCode + "). " +
                        "Si tu disco está muy fragmentado o bloqueado, usa el modo «Grabar en pendrive USB».");
                }
            }
            finally
            {
                try { File.Delete(dpScript); } catch { }
            }

            Exception failure = null;
            string guid = null;
            try
            {
            if (onStep != null) onStep("Copiando sistema vivo de RanitaxOS en " + letter + ":\\…");
            if (onProgress != null) onProgress(40);

            ProcResult tarRes = await RunProcessWithTimeoutAsync(
                SystemExe("tar.exe"),
                "-xf \"" + isoPath + "\" -C " + letter + ":\\",
                600000,
                onLog,
                ct);
            if (tarRes.TimedOut || tarRes.ExitCode != 0)
                throw new InvalidOperationException("Falló la extracción de la ISO en " + letter + ":\\ (código " + tarRes.ExitCode + ").");

            if (onStep != null) onStep("Configurando entradas de arranque UEFI…");
            if (onProgress != null) onProgress(80);

            PatchBootEntries(letter, onLog);

            if (disableFastStartup)
            {
                try
                {
                    object origObj = Registry.GetValue(PowerRegPath, HiberbootValueName, null);
                    File.WriteAllText(letter + @":\" + HiberbootBackupFile, (origObj is int) ? ((int)origObj).ToString() : "none", Encoding.ASCII);

                    if (!(origObj is int) || (int)origObj != 0)
                    {
                        Registry.SetValue(PowerRegPath, HiberbootValueName, 0, RegistryValueKind.DWord);
                        if (onLog != null) onLog("Inicio rápido de Windows desactivado (valor original guardado para restaurar al limpiar).");
                    }
                    else
                    {
                        if (onLog != null) onLog("Inicio rápido de Windows ya estaba desactivado.");
                    }
                }
                catch { }
            }

            guid = await RegisterOneTimeUefiBootAsync(letter, onLog, ct);
            }
            catch (Exception ex)
            {
                failure = ex;
            }

            if (failure != null)
            {
                if (onLog != null) onLog("Deshaciendo cambios: borrando RANITAXBOOT y devolviendo el espacio a C:…");
                try { await CleanNoUsbBootAsync(letter, onLog, CancellationToken.None); }
                catch (Exception cleanEx) { if (onLog != null) onLog("No se pudo deshacer por completo: " + cleanEx.Message); }
                System.Runtime.ExceptionServices.ExceptionDispatchInfo.Capture(failure).Throw();
            }

            if (onProgress != null) onProgress(100);
            if (onStep != null) onStep("¡Listo para reiniciar e instalar RanitaxOS!");
            return guid;
        }

        private static void PatchBootEntries(string letter, Action<string> onLog)
        {
            string efi = letter + @":\EFI\BOOT\BOOTx64.EFI";
            string sfs = letter + @":\ranitax\x86_64\airootfs.sfs";
            if (!File.Exists(efi) || !File.Exists(sfs))
                throw new InvalidOperationException("Faltan archivos de arranque tras extraer la ISO en " + letter + ":\\.");

            string entriesDir = letter + @":\loader\entries";
            if (Directory.Exists(entriesDir))
            {
                foreach (string conf in Directory.GetFiles(entriesDir, "*.conf"))
                {
                    string txt = File.ReadAllText(conf, Encoding.UTF8);
                    string patched = Regex.Replace(txt, @"archisosearchuuid=\S+", "archisolabel=RANITAXBOOT");
                    if (patched != txt)
                    {
                        File.WriteAllText(conf, patched, new UTF8Encoding(false));
                        if (onLog != null) onLog("Ajustado " + Path.GetFileName(conf) + " -> archisolabel=RANITAXBOOT");
                    }
                }
            }
        }

        private static async Task<string> RegisterOneTimeUefiBootAsync(string letter, Action<string> onLog, CancellationToken ct)
        {
            string bcd = SystemExe("bcdedit.exe");
            ProcResult copy = await RunProcessWithTimeoutAsync(bcd, "/copy {bootmgr} /d \"Instalar RanitaxOS\"", 15000, onLog, ct);
            if (copy.ExitCode != 0)
                throw new InvalidOperationException("No se pudo crear la entrada UEFI temporal con bcdedit.");

            Match m = Regex.Match(copy.StdOut, @"\{[0-9a-fA-F\-]{36}\}");
            if (!m.Success)
                throw new InvalidOperationException("bcdedit no devolvió el identificador GUID de arranque.");

            string guid = m.Value;
            File.WriteAllText(letter + @":\ranitax-bcd-guid.txt", guid, Encoding.ASCII);
            ProcResult dev = await RunProcessWithTimeoutAsync(bcd, "/set " + guid + " device partition=" + letter + ":", 10000, onLog, ct);
            ProcResult path = await RunProcessWithTimeoutAsync(bcd, "/set " + guid + @" path \EFI\BOOT\BOOTx64.EFI", 10000, onLog, ct);
            if (dev.ExitCode != 0 || path.ExitCode != 0)
                throw new InvalidOperationException("No se pudo configurar la entrada UEFI temporal con bcdedit.");
            ProcResult seq = await RunProcessWithTimeoutAsync(bcd, "/set {fwbootmgr} bootsequence " + guid, 10000, onLog, ct);
            if (seq.ExitCode != 0)
                throw new InvalidOperationException("No se pudo programar el próximo arranque UEFI (bootsequence).");

            if (onLog != null) onLog("Entrada UEFI única programada: " + guid);
            return guid;
        }

        public static async Task CleanNoUsbBootAsync(string tempDriveLetter, Action<string> onLog, CancellationToken ct)
        {
            if (!NativeWin32.IsAdministrator())
                throw new InvalidOperationException("Se requieren permisos de administrador para limpiar la partición temporal.");

            string bcd = SystemExe("bcdedit.exe");
            string guidFile = string.IsNullOrEmpty(tempDriveLetter) ? "" : (tempDriveLetter + @":\ranitax-bcd-guid.txt");
            if (!string.IsNullOrEmpty(guidFile) && File.Exists(guidFile))
            {
                string guid = File.ReadAllText(guidFile, Encoding.ASCII).Trim();
                if (Regex.IsMatch(guid, @"^\{[0-9a-fA-F\-]{36}\}$"))
                    await RunProcessWithTimeoutAsync(bcd, "/delete " + guid, 10000, onLog, ct);
            }

            string hiberFile = string.IsNullOrEmpty(tempDriveLetter) ? "" : (tempDriveLetter + @":\" + HiberbootBackupFile);
            if (!string.IsNullOrEmpty(hiberFile) && File.Exists(hiberFile))
            {
                try
                {
                    int origVal;
                    string saved = File.ReadAllText(hiberFile, Encoding.ASCII).Trim();
                    if (saved == "none")
                    {
                        using (RegistryKey k = Registry.LocalMachine.OpenSubKey(@"SYSTEM\CurrentControlSet\Control\Session Manager\Power", true))
                        {
                            if (k != null) k.DeleteValue(HiberbootValueName, false);
                        }
                        if (onLog != null) onLog("Inicio rápido de Windows restaurado a su valor original (sin definir).");
                    }
                    else if (int.TryParse(File.ReadAllText(hiberFile, Encoding.ASCII).Trim(), out origVal) && (origVal == 0 || origVal == 1))
                    {
                        Registry.SetValue(PowerRegPath, HiberbootValueName, origVal, RegistryValueKind.DWord);
                        if (onLog != null)
                            onLog("Inicio rápido de Windows restaurado a su valor original (" + (origVal == 1 ? "Activo" : "Apagado") + ").");
                    }
                }
                catch { }
            }

            if (!string.IsNullOrEmpty(tempDriveLetter))
            {
                string dpScript = Path.Combine(Path.GetTempPath(), "ranitax-rmboot.txt");
                File.WriteAllText(dpScript, string.Join("\r\n", new[]
                {
                    "select volume " + tempDriveLetter,
                    "delete partition override",
                    "select volume C",
                    "extend",
                    "exit"
                }), Encoding.ASCII);
                try
                {
                    ProcResult res = await RunProcessWithTimeoutAsync(SystemExe("diskpart.exe"), "/s \"" + dpScript + "\"", 60000, onLog, ct);
                    if (res.ExitCode != 0)
                        throw new InvalidOperationException("No se pudo eliminar RANITAXBOOT por completo (código " + res.ExitCode + ").");
                }
                finally
                {
                    try { File.Delete(dpScript); } catch { }
                }
            }
        }
    }
}
