# Build and release / Compilar e publicar

The Windows installer uses Python 3 and the Windows .NET Framework C# compiler. It embeds the source files from `overlay/`, the upstream licenses, and the cover. It needs no network access during installation.

```powershell
python installer/build.py
```

The executable and its SHA-256 file appear in `dist/`. For a staging folder on another volume, pass its path to the script.

Use an isolated Windows test setup with a pristine client and a compatible local test world. Check a fresh install, the Lua startup logs, relogging, profiles, bag tools, housing, and the calendar. Remove the edition and confirm the client originals are restored byte for byte. Keep versions in sequence and list verified features and setup requirements in each release.

O instalador usa Python 3 e o compilador C# do .NET Framework do Windows. Ele inclui os arquivos de `overlay/`, as licenças e a capa. Os artefatos saem em `dist/`. Antes de publicar, teste instalação, entrada no mundo, recursos do complemento e restauração em uma base isolada. Confira o diff, o conteúdo do executável, as licenças e o SHA-256.
