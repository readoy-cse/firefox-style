# profiles.ps1 - Finds Firefox profiles and reads their display names (shared helper).
# Read-only: this file never changes anything.

function Get-FxSqliteRows {
    param([string]$DbFile, [string]$Sql)

    if (-not ('FxStyleSql' -as [type])) {
        Add-Type -TypeDefinition @"
using System; using System.Runtime.InteropServices; using System.Collections.Generic; using System.Text;
public static class FxStyleSql {
  const string L = "winsqlite3.dll";
  [DllImport(L, CallingConvention=CallingConvention.StdCall)] static extern int sqlite3_open_v2(byte[] f, out IntPtr db, int flags, IntPtr vfs);
  [DllImport(L, CallingConvention=CallingConvention.StdCall)] static extern int sqlite3_prepare_v2(IntPtr db, byte[] sql, int n, out IntPtr st, IntPtr tail);
  [DllImport(L, CallingConvention=CallingConvention.StdCall)] static extern int sqlite3_step(IntPtr st);
  [DllImport(L, CallingConvention=CallingConvention.StdCall)] static extern int sqlite3_column_count(IntPtr st);
  [DllImport(L, CallingConvention=CallingConvention.StdCall)] static extern IntPtr sqlite3_column_text(IntPtr st, int i);
  [DllImport(L, CallingConvention=CallingConvention.StdCall)] static extern int sqlite3_column_bytes(IntPtr st, int i);
  [DllImport(L, CallingConvention=CallingConvention.StdCall)] static extern int sqlite3_finalize(IntPtr st);
  [DllImport(L, CallingConvention=CallingConvention.StdCall)] static extern int sqlite3_close(IntPtr db);
  static byte[] U(string s) { return Encoding.UTF8.GetBytes(s + "\0"); }
  public static List<string[]> Query(string file, string sql, bool immutable) {
    string uri = "file:" + file.Replace("\\", "/") + (immutable ? "?mode=ro&immutable=1" : "?mode=ro");
    IntPtr db; int rc = sqlite3_open_v2(U(uri), out db, 0x01 | 0x40, IntPtr.Zero);
    if (rc != 0) { sqlite3_close(db); throw new Exception("open rc=" + rc); }
    IntPtr st; rc = sqlite3_prepare_v2(db, U(sql), -1, out st, IntPtr.Zero);
    if (rc != 0) { sqlite3_close(db); throw new Exception("prepare rc=" + rc); }
    var res = new List<string[]>();
    while (sqlite3_step(st) == 100) {
      int n = sqlite3_column_count(st); var row = new string[n];
      for (int i = 0; i < n; i++) {
        IntPtr p = sqlite3_column_text(st, i); int len = sqlite3_column_bytes(st, i);
        if (p == IntPtr.Zero) { row[i] = ""; continue; }
        var b = new byte[len]; Marshal.Copy(p, b, 0, len); row[i] = Encoding.UTF8.GetString(b);
      }
      res.Add(row);
    }
    sqlite3_finalize(st); sqlite3_close(db); return res;
  }
}
"@
    }

    try   { return [FxStyleSql]::Query($DbFile, $Sql, $false) }
    catch { return [FxStyleSql]::Query($DbFile, $Sql, $true) }
}

function Get-FxProfileNameMap {
    # folder-name -> display-name
    param([string]$FirefoxRoot)
    $map = @{}

    # 1) Legacy profile list: profiles.ini
    $ini = Join-Path $FirefoxRoot "profiles.ini"
    if (Test-Path $ini) {
        $sec = @{}
        foreach ($line in @(Get-Content $ini) + '[__end__]') {
            if ($line -match '^\s*\[') {
                if ($sec.Path -and $sec.Name) { $map[($sec.Path -split '[\\/]')[-1]] = $sec.Name }
                $sec = @{}
            } elseif ($line -match '^\s*(Name|Path)\s*=\s*(.*?)\s*$') {
                $sec[$Matches[1]] = $Matches[2]
            }
        }
    }

    # 2) New profile system (Firefox 138+): Profile Groups\*.sqlite  (takes priority)
    $groups = Join-Path $FirefoxRoot "Profile Groups"
    if (Test-Path $groups) {
        foreach ($db in Get-ChildItem $groups -Filter *.sqlite -File) {
            try {
                foreach ($row in (Get-FxSqliteRows -DbFile $db.FullName -Sql "select path, name from Profiles")) {
                    if ($row[0] -and $row[1]) { $map[($row[0] -split '[\\/]')[-1]] = $row[1] }
                }
            } catch {
                # If names cannot be read, folder names are shown instead; applying still works.
            }
        }
    }
    return $map
}

function Get-FxProfiles {
    param([string]$ProfilesRoot, [string]$CssFile)

    if (-not (Test-Path $ProfilesRoot)) { return @() }
    $names   = Get-FxProfileNameMap -FirefoxRoot (Split-Path $ProfilesRoot -Parent)
    $cssHash = if ($CssFile -and (Test-Path $CssFile)) { (Get-FileHash $CssFile).Hash } else { $null }

    $list = foreach ($d in Get-ChildItem $ProfilesRoot -Directory | Sort-Object Name) {
        if ($d.Name -like 'MozillaBackgroundTask*') { continue }
        $known = $names.ContainsKey($d.Name)
        $used  = Test-Path (Join-Path $d.FullName "prefs.js")
        if (-not ($known -or $used)) { continue }

        $dest  = Join-Path $d.FullName "chrome\userChrome.css"
        $state = if (-not (Test-Path $dest)) { "none" }
                 elseif ($cssHash -and ((Get-FileHash $dest).Hash -eq $cssHash)) { "applied" }
                 else { "different" }

        [pscustomobject]@{
            Name   = if ($known) { $names[$d.Name] } else { $d.Name }
            Folder = $d.Name
            Path   = $d.FullName
            Opened = $used
            Style  = $state
        }
    }
    return @($list)
}
