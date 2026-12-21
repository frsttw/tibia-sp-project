using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.IO.Compression;
using System.Linq;
using System.Reflection;
using System.Security.Cryptography;
using System.Text;
using System.Text.RegularExpressions;

internal sealed class Package : IDisposable
{
    private readonly ZipArchive archive;
    private readonly string client;
    private readonly string server;
    private readonly string backup;
    private readonly string manifest;
    private readonly List<Entry> entries = new List<Entry>();

    private sealed class Entry
    {
        public string Path, Expected, Installed, Target;
    }

    public Package(string clientFolder, string serverFolder)
    {
        client = Root(clientFolder);
        server = Root(serverFolder);
        if (Inside(client, server) || Inside(server, client))
            throw new InvalidOperationException("Separate client and server folders are required.");
        backup = Path.Combine(client, ".frstt-edition");
        SafePath(backup);

        archive = new ZipArchive(Assembly.GetExecutingAssembly().GetManifestResourceStream("Payload"));
        using (var reader = new StreamReader(archive.GetEntry("manifest.tsv").Open()))
            manifest = reader.ReadToEnd();
        foreach (string line in manifest.Split('\n'))
        {
            string[] fields = line.Split('\t');
            bool isClient = fields[0].StartsWith("client/", StringComparison.Ordinal);
            entries.Add(new Entry
            {
                Path = fields[0], Expected = fields[1], Installed = fields[2],
                Target = SafePath(Path.Combine(isClient ? client : server, fields[0].Substring(7)))
            });
        }
    }

    public void Dispose() { archive.Dispose(); }

    private static bool Inside(string folder, string path)
    {
        return (path + "\\").StartsWith(folder.TrimEnd('\\') + "\\", StringComparison.OrdinalIgnoreCase);
    }

    private static string Root(string path)
    {
        if (String.IsNullOrWhiteSpace(path) || !Path.IsPathRooted(path))
            throw new DirectoryNotFoundException("Select both base folders.");
        string full = Path.GetFullPath(path);
        if (full.StartsWith(@"\\") || full == Path.GetPathRoot(full) || !Directory.Exists(full))
            throw new DirectoryNotFoundException(full);
        if (new DriveInfo(Path.GetPathRoot(full)).DriveType != DriveType.Fixed)
            throw new InvalidOperationException("Select a local fixed drive.");
        return SafePath(full.TrimEnd('\\'));
    }

    private static string SafePath(string path)
    {
        for (string entry = path; !String.IsNullOrEmpty(entry); entry = Path.GetDirectoryName(entry))
        {
            try
            {
                if ((File.GetAttributes(entry) & FileAttributes.ReparsePoint) != 0)
                    throw new IOException("A folder or file is redirected: " + entry);
            }
            catch (FileNotFoundException) { }
            catch (DirectoryNotFoundException) { }
        }
        return path;
    }

    private static string Hash(byte[] bytes, bool normalize)
    {
        if (normalize)
        {
            var text = Encoding.UTF8.GetString(bytes).TrimStart('\uFEFF').Replace("\r\n", "\n");
            bytes = Encoding.UTF8.GetBytes(text);
        }
        using (var sha = SHA256.Create())
            return BitConverter.ToString(sha.ComputeHash(bytes)).Replace("-", "").ToLowerInvariant();
    }

    private static void CheckClosed(string binary, string path)
    {
        foreach (var process in Process.GetProcessesByName(binary))
        {
            using (process)
            {
                string executable;
                try { executable = process.MainModule.FileName; }
                catch (System.ComponentModel.Win32Exception) { continue; }
                catch (InvalidOperationException) { continue; }
                if (Inside(path, executable))
                    throw new IOException("Close " + binary + " before continuing.");
            }
        }
    }

    private void CheckBase()
    {
        if (!File.Exists(SafePath(Path.Combine(client, "init.lua"))) ||
            !File.Exists(SafePath(Path.Combine(server, "canary.exe"))) ||
            !Directory.Exists(SafePath(Path.Combine(server, "data", "scripts"))))
            throw new IOException("Select the roots of OTClient 4.2 and Canary 3.6.1.");
        string config = File.ReadAllText(SafePath(Path.Combine(server, "config.lua")));
        var address = Regex.Matches(config, @"(?m)^\s*ip\s*=\s*""([^""]+)""[ \t]*(?:--[^\r\n]*)?\r?$");
        var binding = Regex.Matches(config, @"(?m)^\s*bindOnlyGlobalAddress\s*=\s*(true|false)[ \t]*(?:--[^\r\n]*)?\r?$");
        if (address.Count != 1 || address[0].Groups[1].Value != "127.0.0.1" ||
            binding.Count != 1 || binding[0].Groups[1].Value != "true")
            throw new IOException("Canary needs ip = \"127.0.0.1\" and bindOnlyGlobalAddress = true.");
    }

    private static void Write(string path, byte[] data)
    {
        Directory.CreateDirectory(Path.GetDirectoryName(path));
        string temporary = Path.Combine(Path.GetDirectoryName(path), Guid.NewGuid().ToString("N") + ".tmp");
        try
        {
            File.WriteAllBytes(temporary, data);
            if (File.Exists(path)) File.Replace(temporary, path, null);
            else File.Move(temporary, path);
        }
        finally { if (File.Exists(temporary)) File.Delete(temporary); }
    }

    private byte[] Resource(string name)
    {
        using (var output = new MemoryStream())
        {
            using (Stream stream = archive.GetEntry(name).Open()) stream.CopyTo(output);
            return output.ToArray();
        }
    }

    private string Original(Entry entry)
    {
        return SafePath(Path.Combine(backup, "originals", entry.Path));
    }

    private void Snapshot()
    {
        string staging = Path.Combine(client, ".frstt-edition-backup-" + Guid.NewGuid().ToString("N"));
        foreach (var entry in entries.Where(entry => entry.Expected != "-"))
        {
            byte[] original = File.ReadAllBytes(entry.Target);
            if (Hash(original, true) != entry.Expected)
                throw new IOException("Incompatible client file: " + entry.Path);
            Write(Path.Combine(staging, "originals", entry.Path), original);
        }
        foreach (string name in new[] { "OTClient.txt", "Canary.txt", "CREDITS.md" })
            Write(Path.Combine(staging, "licenses", name), Resource("licenses/" + name));
        Write(Path.Combine(staging, "manifest.tsv"), Encoding.UTF8.GetBytes(manifest));
        Write(Path.Combine(staging, "server.txt"), Encoding.UTF8.GetBytes(server));
        Directory.Move(staging, backup);
    }

    public void Run(string action)
    {
        if (action != "remove") CheckBase();
        using (Lock(client))
        using (Lock(server))
        {
            bool existing = Directory.Exists(backup);
            if (existing &&
                (!String.Equals(File.ReadAllText(SafePath(Path.Combine(backup, "server.txt"))), server,
                                StringComparison.OrdinalIgnoreCase) ||
                 File.ReadAllText(SafePath(Path.Combine(backup, "manifest.tsv"))) != manifest))
                throw new IOException("Use the original installer and server folder to remove the previous edition.");
            if (action == "remove" && !existing) throw new IOException("There is no installation to remove.");

            foreach (Entry entry in entries)
            {
                string actual = File.Exists(entry.Target)
                    ? Hash(File.ReadAllBytes(entry.Target), true) : "-";
                if (actual != entry.Expected && (!existing || actual != entry.Installed))
                    throw new IOException("An incompatible or edited file was found: " + entry.Path);
                if (existing && entry.Expected != "-" &&
                    Hash(File.ReadAllBytes(Original(entry)), true) != entry.Expected)
                    throw new IOException("The backup is damaged: " + entry.Path);
            }
            if (action == "check") return;

            CheckClosed("otclient_dx_x64", client);
            CheckClosed("otclient_gl_x64", client);
            CheckClosed("otclient", client);
            CheckClosed("canary", server);
            if (action == "install")
            {
                if (!existing) Snapshot();
                foreach (Entry entry in entries)
                    Write(entry.Target, Resource(entry.Path));
            }
            else
            {
                foreach (Entry entry in entries)
                {
                    if (entry.Expected != "-") Write(entry.Target, File.ReadAllBytes(Original(entry)));
                    else if (File.Exists(entry.Target)) File.Delete(entry.Target);
                }
                Directory.Move(backup, Path.Combine(client, ".frstt-edition-removed-" + Guid.NewGuid().ToString("N")));
            }
        }
    }

    private static FileStream Lock(string folder)
    {
        return new FileStream(SafePath(Path.Combine(folder, ".frstt-edition.lock")),
            FileMode.OpenOrCreate, FileAccess.ReadWrite, FileShare.None, 1, FileOptions.DeleteOnClose);
    }
}
