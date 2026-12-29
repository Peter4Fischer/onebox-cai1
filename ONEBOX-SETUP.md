# ONEBOX-SETUP — Gedächtnisdatei für D365 F&SCM Onebox-Neuaufsetzung

> **Anweisung an den Agenten (zuerst lesen):**
> Diese Datei beschreibt das **Grundsetup** auf einer frisch aus LCS deployten Onebox:
> MCP-Server (d365fo + microsoft-learn), Quellcode-Index, Warehouse Management mobile app
> und der PerfCounter-/Nummernkreis-Fix. Sie ist bewusst **eigenständig** — alle nötigen
> Informationen stehen hier drin, es gibt keine Abhängigkeiten zu anderen Projekten.
> Arbeite die Abschnitte in der Reihenfolge 1 → 5 ab. Jeder Abschnitt endet mit einem
> **Verifikations-Schritt**. Schritte, die **der Benutzer manuell** machen muss
> (Portale, D365-UI), sind in **§6** zusammengefasst — dem Benutzer frühzeitig sagen,
> damit er sie parallel erledigen kann.
> Zuletzt aktualisiert: 2026-12-29 (Grundsetup verifiziert auf Onebox 10.0.48, Box seit
> 2026-12-26 auf 10.0.50; §9 „Cloud-Testumgebung“ ergänzt).

> **Basisordner:** Alle Codeblöcke unten gehen von
> `C:\Users\localadmin\Desktop\VibeConfig\Onebox-Backup-Template\` aus.
> Liegt der Ordner woanders, nur diese Pfade in den Codeblöcken anpassen — die
> `*.ps1`-Skripte darin lokalisieren sich seit 2026-08-17 selbst über `$PSScriptRoot`
> und brauchen **keine** Anpassung mehr.

> **Platzhalter:** IDs, URLs und Tenant-Namen stehen hier bewusst als `<…>`-Platzhalter,
> damit die Datei als weitergebbares Template taugt. Die realen Werte der jeweiligen Box
> stehen in `d365fo-mcp\.env` bzw. in `C:\AOSService\WebRoot\web.config`.

> **Nicht im Git-Repository** (`Peter4Fischer/onebox-cai1`): Vier Dinge sind per `.gitignore`
> ausgeschlossen, weil sie ein Secret enthalten oder GitHubs 100-MB-Grenze sprengen. Nach einem
> frischen `git clone` fehlen sie und müssen lokal erzeugt werden:
> - `d365fo-mcp\.env` — aus `d365fo-mcp\.env.example` kopieren und ausfüllen → **§2.3**
> - `d365fo-mcp\.venv\` — neu bauen → **§2.1**
> - `d365-source-index\index.sqlite` (89 MB) — neu bauen mit `build_index.py` → **§4**
> - `wma\WarehouseManagementApp.msixbundle` (124 MB) — erneut herunterladen → **§5**
>
> Im Backup-Ordner (§0) sind sie dagegen enthalten — Backup und Repo sind zwei getrennte Wege.

---

## 0. Backup & Restore

**Backup-Ordner:** `C:\Users\localadmin\Desktop\Onebox-Backup\` — enthält alles Nötige
inkl. dieser Datei. Diesen einen Ordner extern sichern (OneDrive/Netzlaufwerk/Repo).

**Restore auf neuer Box:** Ordnerinhalt an den gewünschten Ort zurückkopieren
(Unterstruktur ist identisch), dann hier bei §1 weiter. Der Zielort ist frei wählbar —
die `*.ps1`-Skripte finden sich selbst; anzupassen sind nur die Pfade in `.mcp.json`
und in den Codeblöcken dieser Datei.

**Umzug mit Datenübernahme** — neuer Host-PC, frische VHD einer neueren Version,
gleicher Datenbestand (Mandant, Einrichtung, gebuchte Belege): → **§8**.

Inhalt des Backups:

| Pfad im Backup | Zweck |
|---|---|
| `ONEBOX-SETUP.md` | Diese Datei |
| `Fix-PerfCounters.ps1` | PerfCounter-/Nummernkreis-Fix (§1) |
| `.mcp.json` | MCP-Registrierung beider Server (§2.5/§3) |
| `d365fo-mcp\` | Skripte, README, `.env` — **ohne** `.venv` (wird neu gebaut) |

⚠️ **In der Template-Variante fehlen `.mcp.json` und `d365fo-mcp\.env`** — beide enthalten
box-spezifische Werte (die `.env` zusätzlich das Secret) und werden in §2.3/§2.5 neu
angelegt. In einem *echten* Backup einer laufenden Box sollten beide dabei sein.
| `d365-source-index\build_index.py` | Index-Builder (Index selbst wird neu gebaut) |
| `wma\` | Warehouse Management App: Installer (`WarehouseManagementApp.msixbundle`), `connections.json`, Setup-Handbuch (`WMS_App_Setup_Manual.docx`) |

⚠️ Die `d365fo-mcp\.env` enthält ein **Client-Secret** — Backup-Ordner entsprechend schützen.

---

## 1. PerfCounter-Fix (Nummernkreis-Bug)

**Symptom auf frischer Onebox:** Fehler bei Nummernkreisen/Belegerstellung, weil die
Performance-Counter-Kataloge einiger Modelle nicht registriert sind (bekannter Onebox-Bug;
kann versionsabhängig auftreten oder auch nicht — **bei Bedarf** ausführen, schadet nicht).

**Aktion (als Administrator):**
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File C:\Users\localadmin\Desktop\VibeConfig\Onebox-Backup-Template\Fix-PerfCounters.ps1
```
Das Skript kopiert für die Modelle **Subledger, Tax, SourceDocumentation, ProductConfiguration**
die `*.Instrumentation.dll` nach `C:\AOSService\PackagesLocalDirectory\Bin` und ruft dort
`PerformanceCounterCatalog.Setup()` auf. Erwartete Ausgabe: `[OK]` je Katalog.

**Zwei unkritische Meldungen** (beide beobachtet am 2026-08-17 auf 10.0.48):
- `[INFO] … Bin-DLL gesperrt (vom AOS geladen) - verwende vorhandene Kopie` — das Skript
  fängt das ab und registriert gegen die bereits vorhandene Bin-Kopie. Kein Handlungsbedarf.
- `[SKIP] ProductConfiguration: Quelle nicht vorhanden` — das Modell ist auf dieser
  Onebox schlicht nicht deployt, es gibt nichts zu registrieren. **Kein Fehler.**

**Verifikation:** `[OK]`-Zeilen; anschließend Nummernkreis-Testbuchung in D365.

---

## 2. MCP-Server `d365fo` (Onebox-Anbindung)

Community-Server **`d365fo-client`** (Python-Paket, FastMCP), weil der offizielle
Microsoft-ERP-MCP-Server auf lokalen Oneboxen (CHE) nicht läuft. Hintergründe auch in
`d365fo-mcp\README.md`.

### 2.0 Python installieren (auf frischer Onebox nicht vorhanden!)
Eine frisch deployte Onebox hat **kein Python** — und **kein winget**, der Installer muss
also direkt von python.org geladen werden:
```powershell
$u='https://www.python.org/ftp/python/3.13.15/python-3.13.15-amd64.exe'
$o="$env:TEMP\python-3.13.15-amd64.exe"
$ProgressPreference='SilentlyContinue'
Invoke-WebRequest $u -OutFile $o -UseBasicParsing
Start-Process $o -ArgumentList '/quiet','InstallAllUsers=1','PrependPath=1','Include_launcher=1' -Wait
```
`PrependPath=1` wirkt erst in **neu gestarteten** Shells. In der laufenden Session
stattdessen den absoluten Pfad `C:\Program Files\Python313\python.exe` verwenden.

### 2.1 Python-Umgebung bauen
```powershell
cd C:\Users\localadmin\Desktop\VibeConfig\Onebox-Backup-Template\d365fo-mcp
& 'C:\Program Files\Python313\python.exe' -m venv .venv    # zuletzt Python 3.13.15
.venv\Scripts\pip.exe install d365fo-client==0.3.7
.venv\Scripts\pip.exe install "mcp==1.29.0"                # ZWINGEND, siehe unten
```

⚠️ **Der `mcp`-Pin ist nicht optional.** `d365fo-client 0.3.7` deklariert die Abhängigkeit
`mcp` **ohne Versionsgrenze**. pip zieht deshalb automatisch die neueste — inzwischen
`mcp 2.0.0`, und dort wurde `mcp.server.fastmcp` entfernt. Ohne den Pin startet der Server
gar nicht:
```
ModuleNotFoundError: No module named 'mcp.server.fastmcp'
```
`1.29.0` ist die letzte 1.x und funktioniert. Bei einem künftigen `d365fo-client`-Update
zuerst prüfen, ob es auf die 2.x-API portiert wurde.

**Schnelltest (vor allem Weiteren):**
```powershell
.venv\Scripts\python.exe -c "from mcp.server.fastmcp import FastMCP; import d365fo_client; print('OK')"
```

### 2.2 Known-Bug patchen (Update/Delete in 0.3.7)
**Fehlerbild:** Bei allen Update-/Delete-Aufrufen über MCP: „Could not retrieve schema".
**Ursache:** `_validate_entity_schema_and_keys` in
`.venv\Lib\site-packages\d365fo_client\mcp\mixins\base_tools_mixin.py` übergibt den
**Entity-Set-Namen** (z. B. „Ledgers") an `get_public_entity_info()`, das den
**Entity-Namen** („Ledger") erwartet → Schema nie gefunden.
**Fix:** In der Funktion die Namensauflösung auf
`get_public_entity_schema_by_entityset(entity_name).name` umstellen.
**Revert:** `.venv\Scripts\pip.exe install --force-reinstall d365fo-client==0.3.7`.
**Workaround ohne Patch:** Updates/Deletes direkt über die Bibliothek:
`.venv\Scripts\python.exe do_update.py update <EntitySet> <KeyJSON> <DataJSON>` (bzw. `delete`).
**Wichtig:** Der Patch greift erst nach **Neustart der CLI-Session** (der MCP-Prozess
läuft innerhalb der Session; IDE-Neustart allein reicht nicht).

**Konkrete Fundstelle (Stand 0.3.7):** `_resolve_entity_name()` gibt
`schema.entity_set_name` zurück (also „Ledgers"), dieser Wert geht unverändert in
`get_public_entity_info()`, das den Entity-Namen erwartet. Fix: im Rumpf von
`_validate_entity_schema_and_keys` direkt
`await client.get_public_entity_schema_by_entityset(entity_name)` aufrufen und dessen
`.name` als `resolved_name` verwenden. `_resolve_entity_name()` selbst **nicht** ändern —
es wird an anderer Stelle korrekt für Query-Zwecke genutzt und muss den Set-Namen liefern.

**Patch-Kontrolle:**
```powershell
.venv\Scripts\python.exe -c "import inspect;from d365fo_client.mcp.mixins.base_tools_mixin import BaseToolsMixin as B;print('Patch aktiv:','get_public_entity_schema_by_entityset' in inspect.getsource(B._validate_entity_schema_and_keys))"
```

### 2.3 `.env` prüfen/anlegen (Credentials)
Pfad: `d365fo-mcp\.env` (im Backup enthalten, **nicht im Git-Repo** — dort liegt nur die
Vorlage `d365fo-mcp\.env.example` zum Kopieren). Danach ACL härten
(nur SYSTEM/Administrators/localadmin). Variablen:

| Variable | Wert |
|---|---|
| `D365FO_BASE_URL` | `https://<onebox-name>.cloud.onebox.dynamics.com/` — **Trailing-Slash zwingend!** Ohne `/` ignoriert der Client die Credentials (Modus `profile_only`). Auf neuer Box prüfen, ob die URL gleich geblieben ist. |
| `D365FO_TENANT_ID` | `<TENANT-ID>` (Tenant `<tenant>.onmicrosoft.com`) |
| `D365FO_CLIENT_ID` | **Auf neuer Box prüfen!** Aus `C:\AOSService\WebRoot\web.config` → Eintrag `Aad.Realm` (zuletzt `<CLIENT-ID>`). Kann pro Deployment abweichen. |
| `D365FO_CLIENT_SECRET` | Secret zur obigen App. Falls unbekannt/abgelaufen oder ClientId abweicht → **Benutzer-Schritt, siehe §6.1**. |
| `D365FO_VERIFY_SSL` | `false` (Onebox = Self-Signed-Zertifikat) |

Secret ohne Klartext im Chat eintragen: `set-secret.ps1` ausführen (fragt verdeckt ab)
oder `.env` direkt in Notepad bearbeiten (kein Leerzeichen/keine Anführungszeichen).

### 2.4 D365-seitige Voraussetzung
Die ClientId muss in D365 unter **System administration → Setup → Azure Active Directory
applications** einem D365-User zugeordnet sein (zuletzt: **Admin**, SystemAdministrator).
Ohne Mapping → HTTP **403** bei gültigem Token. → **Benutzer-Schritt, siehe §6.2.**

### 2.5 Start-Wrapper + Registrierung
`start-d365fo-mcp.ps1` (im Ordner): lädt `.env` in Env-Vars, setzt zwingend
`PYTHONUTF8=1` + `PYTHONIOENCODING=utf-8` (sonst „charmap codec"-Crash der Emoji-Ausgaben),
startet `.venv\Scripts\d365fo-fastmcp-server.exe --transport stdio`.

`.mcp.json` (im Projektordner der CLI; Vorlage liegt im Backup):
```json
{
  "mcpServers": {
    "d365fo": {
      "command": "powershell",
      "args": ["-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass",
               "-File", "C:\\Users\\localadmin\\Desktop\\VibeConfig\\Onebox-Backup-Template\\d365fo-mcp\\start-d365fo-mcp.ps1"]
    },
    "microsoft-learn": { "type": "http", "url": "https://learn.microsoft.com/api/mcp" }
  }
}
```
Danach **CLI-Session neu starten** und die projekt-scoped Server bestätigen.

### 2.6 Stolpersteine
- **Kaltstart:** Der erste d365fo-Aufruf nach (Neu)Start kann in einen Timeout laufen →
  denselben Aufruf einfach wiederholen, danach läuft alles.
- **Fehlendes §6.2-Mapping sieht aus wie ein Timeout, nicht wie ein 403.** Entity-Endpoints
  wie `/data/LegalEntities` hängen bei fehlender Autorisierung bis ins Timeout (240s+),
  statt sauber 403 zu liefern. Nur der **Service-Root `/data` antwortet in ~3s mit 403** —
  das ist der Endpoint zum Diagnostizieren. Vorgehen bei Verbindungsproblemen deshalb
  immer gestaffelt (siehe §2.7).
- **DNS:** Löst die Box keine öffentlichen Namen auf: `8.8.8.8` als primären DNS auf dem
  externen Interface setzen, den internen DNS als Fallback (zuletzt „Ethernet 3" mit
  `172.27.32.1`; am `Default Switch` seit 2026-12-27 „Ethernet 4" mit `172.23.80.1`).
  Am `Default Switch` ist das **Pflicht**: Sein DNS-Proxy liefert für manche Namen „Bad DNS
  packet" (so bei `github.com`, `git push` scheitert mit „Could not resolve host"), während
  andere wie `api.anthropic.com` funktionieren. Prüfen und setzen:
  ```powershell
  Resolve-DnsName github.com -DnsOnly                     # Fehler? Dann:
  Set-DnsClientServerAddress -InterfaceAlias '<Adapter>' -ServerAddresses '8.8.8.8','<Gateway>'
  ```
  Der Gateway des `Default Switch` wechselt mit Host-Neustarts; der Fallback veraltet dann,
  `8.8.8.8` trägt weiter.
- **Mehrere Oneboxen parallel:** Der Server unterstützt Profile
  (`d365fo_create_profile`, `d365fo_set_default_profile`, `profile`-Parameter an allen Tools).
  Pro Umgebung ein Profil mit eigener `baseUrl` + eigenem `credentialSource` anlegen statt
  die `.env` umzuschreiben.

### 2.7 Verifikation
1. `d365fo_test_connection` → erfolgreich.
2. `d365fo_query_entities` auf `LegalEntities` → Mandantenliste kommt zurück.
3. Alternativ ohne Agent: `test-connection.ps1` bzw. Kommando im README („Verbindung testen").
   Erwartete Ausgabe: `✅ OData API connection successful` + `✅ Metadata API connection successful`.

**MCP-Server prüfen, ohne die Session neu zu starten:** Der Wrapper lässt sich per
stdio-Handshake testen (`initialize` + `tools/list` als JSON-RPC auf stdin). Erwartung:
`d365fo-fastmcp-server` meldet sich und registriert **49 Tools** (Stand 0.3.7 / mcp 1.29.0).
Das verifiziert `.env`-Laden, UTF-8-Setup und den `mcp`-Pin in einem Rutsch — sonst merkt
man einen Startfehler erst nach dem Session-Neustart.

**Gestaffelte Fehlersuche** — trennt sauber „Secret kaputt" von „Mapping fehlt":

| Stufe | Test | Fehler bedeutet |
|---|---|---|
| 1 | Token bei `login.microsoftonline.com` per `client_credentials`, Scope `<base-url>/.default` | Secret falsch/abgelaufen, ClientId oder Tenant falsch → §6.1 |
| 2 | `GET <base-url>/data` mit `Authorization: Bearer <token>` | **403** = Token gültig, aber ClientId keinem D365-User zugeordnet → §6.2 |
| 3 | `GET <base-url>/data/LegalEntities?$top=1` | erst hier auf echte Datenfehler prüfen |

Bei Stufe 1 lohnt ein Blick in die Token-Claims: `aud` muss die Onebox-URL sein,
`appid` die ClientId aus der `.env`.

**Mapping direkt in der DB prüfen** (schneller als der Weg durch die D365-UI, nur SELECT):
```sql
SELECT AADCLIENTID, USERID, NAME FROM SYSAADCLIENTTABLE WHERE AADCLIENTID = '<CLIENT-ID>'
```
gegen `Server=localhost;Database=AxDB;Integrated Security=True`. Kein Treffer → §6.2 fehlt.
Den Eintrag **nicht** per SQL anlegen (umgeht die D365-Validierung, nicht supportet),
sondern über die UI.

---

## 3. MCP-Server `microsoft-learn`

Rein passiv (HTTP, ohne Auth): Eintrag steht bereits in der `.mcp.json` oben (§2.5).
Tools: `microsoft_docs_search`, `microsoft_docs_fetch`, `microsoft_code_sample_search`.

**Verifikation:** `microsoft_docs_search` mit beliebigem D365-Begriff → Trefferliste.

---

## 4. Quellcode-Suche (X++-Ordnerstruktur)

X++-Quellcode der Onebox liegt unter `C:\AosService\PackagesLocalDirectory\<Model>\<Package>\Ax<Typ>\<Element>.xml`.

**Zwei Wege:**
1. **Direkt** mit Grep/Glob über diesen Baum (immer aktuell, kein Setup).
2. **SQLite-Index** (schnell bei Namenssuche): einmalig bauen via
   ```powershell
   & 'C:\Program Files\Python313\python.exe' C:\Users\localadmin\Desktop\VibeConfig\Onebox-Backup-Template\d365-source-index\build_index.py
   ```
   Ergebnis: `d365-source-index\index.sqlite` (rund 89 MB, **nicht im Git-Repo** — nach einem
   Clone immer neu bauen), Tabelle `elements(type, name, model, package, path)`.
   Nach jedem Update/Hotfix der Box neu bauen.

**Verifikation:** Index baut fehlerfrei; Beispielabfrage liefert Elemente.

---

## 5. Warehouse Management mobile app

Material im Backup-Ordner `wma\`:
- `WarehouseManagementApp.msixbundle` — Installer (offizieller Microsoft-App-Center-Download,
  `aka.ms/wma-windows-official-release`; zuletzt v4.1.4.0). **Nicht im Git-Repo** (124 MB,
  über GitHubs Limit) — bei Bedarf über den obigen Link neu ziehen.
- `connections.json` — vorkonfigurierte Verbindung (AuthCloud **AzureGlobal**,
  UsernamePassword, Resource = Onebox-URL, Company = Mandant)
- `WMS_App_Setup_Manual.docx` — Setup-Handbuch

**Setup:**
1. Installieren per Sideload (Onebox hat keinen Store/winget):
   ```powershell
   Add-AppxPackage C:\Users\localadmin\Desktop\VibeConfig\Onebox-Backup-Template\wma\WarehouseManagementApp.msixbundle
   ```
2. `connections.json` anpassen (Resource-URL der neuen Box, Company = Ziel-Mandant) und nach
   `%LocalAppData%\Packages\Microsoft.WarehouseManagement_8wekyb3d8bbwe\LocalState` kopieren
   → Auto-Import beim ersten App-Start.
3. Anmeldung in der App: **Entra-Benutzer** (D365-User, z. B. Admin), danach Warehouse-Login
   (Worker-ID + Passwort, wird in D365 unter *Warehouse management → Setup → Worker* angelegt).

**Generische Fallstricke (versionsbedingt, unabhängig vom Projekt):**
- Wave-Methoden müssen in einem **neuen Mandanten** einmalig per *Wave process methods →
  Regenerate methods* erzeugt werden, sonst sind sie leer.
- Wave-Templates ab 10.0.40+ brauchen 4 Methoden: `createLoads → allocate → createWork → validateWave`.
- Platzformate (Location formats) kürzen IDs auf die Formatlänge → Lagerplatz-IDs kurz wählen
  (zuletzt ≤10 Zeichen).
- WHSWorkExecute (Emulator) wird bewusst **nicht** verwendet.

**Verifikation:** App startet, Verbindung importiert, Login mit Worker möglich, MDE-Menü sichtbar.

---

## 6. Manuelle Schritte durch den Benutzer (kein Agent möglich)

Diese Schritte kann der Agent **nicht** selbst ausführen — dem Benutzer frühzeitig geben:

### 6.1 Entra: Client-Secret für die AOS-App erstellen (falls nötig)
Die App-Registrierung selbst existiert bereits — sie wird vom LCS-Deployment mit der
Onebox angelegt (ClientId steht in `C:\AOSService\WebRoot\web.config` → `Aad.Realm`).
**Keine neue App anlegen.** Nötig ist nur:
1. Entra-Portal → **App registrations** → die AOS-App (ClientId aus web.config) →
   **Certificates & secrets** → **New client secret** → Wert sofort kopieren.
2. Wert per `set-secret.ps1` in die `.env` eintragen (oder Notepad).
3. Hinweis: Dieselbe App kann von **mehreren Oneboxen parallel** genutzt werden, solange
   die ClientId in der jeweiligen `web.config` übereinstimmt. Dann reicht das vorhandene
   Secret aus der gesicherten `.env` — nichts Neues nötig.

### 6.2 D365 F&SCM: App-Registrierung hinterlegen
**System administration → Setup → Azure Active Directory applications** →
**New**: ClientId (aus §2.3), Name frei wählbar, **User ID = Admin** (oder schmalerer
Service-User). Ohne dieses Mapping → HTTP 403 trotz gültigem Token.

### 6.3 Kleinigkeiten
- `Fix-PerfCounters.ps1` muss **als Administrator** laufen (§1).
- Ggf. DNS-Fix auf dem externen Interface (§2.6).
- Erster Login in der Warehouse App mit dem **Entra-Benutzer** (§5).

---

## 7. Gesamt-Abnahme nach Neuaufsetzung

0. Python installiert, `from mcp.server.fastmcp import FastMCP` läuft durch (§2.0/§2.1).
1. Fix-PerfCounters ausgeführt (§1) — falls Nummernkreis-Fehler auftraten.
2. `d365fo_test_connection` + `LegalEntities`-Query OK (§2.7).
3. `microsoft_docs_search` liefert Treffer (§3).
4. Quellcode-Index gebaut oder Grep über `PackagesLocalDirectory` funktioniert (§4).
5. Warehouse App installiert + Verbindung da + Login OK (§5).

---

## 8. Umzug auf eine neue Box mit Datenübernahme

> **Nicht Teil des Grundsetups.** Dieser Abschnitt beschreibt den Fall: **neuer Host-PC,
> frische VHD einer neueren Version, derselbe Datenbestand** — Mandant, Einrichtung und
> gebuchte Belege sollen mitkommen. Reihenfolge **8.1 → 8.8**; die Werkzeugkette danach
> einmal über §1–§5.
>
> ⚠️ Geschrieben am 2026-10-25 für den Sprung **10.0.48 → 10.0.49**, in dieser Form **noch
> nicht durchlaufen**. Die SQL-Blöcke sind Standardprozeduren, die Reihenfolge ist aus der
> Microsoft-Doku abgeleitet. Beim ersten echten Durchlauf korrigieren und die
> Änderungshistorie ergänzen.

### 8.0 Zwei Wege — und welcher wann

| Weg | Vorgehen | Dafür | Dagegen |
|---|---|---|---|
| **1 — Neue VHD + AxDB einspielen** | frische Ziel-VHD aufsetzen, `.bak` der alten AxDB restoren, Vollsynchronisierung | Zielversion von Anfang an sauber, kein Update-Paket nötig | die Datenübernahme ist der riskante Teil; versionsspezifische Datenupgrade-Skripte laufen **nicht** mit (→ 8.9) |
| **2 — Alte VHD mitnehmen + Update** | vorhandenes VHD auf den neuen Host kopieren, Binär-Update-Paket per `AXUpdateInstaller` anwenden | keine Datenübernahme, also kein Datenrisiko; vollständiger Update-Pfad inklusive Datenupgrade | Update-Paket aus der LCS Shared Asset Library nötig, Paketanwendung auf einer Onebox ist fummelig |

Unten steht **Weg 1** (8.1–8.9). Wenn die Zielversion zweitrangig ist und nur der Rechner
wechselt, ist Weg 2 der ruhigere — ohne Update-Paket beschrieben in **8.10**, mit Update auf
10.0.50 in **8.11** (der für den Notebook-Wechsel gewählte Weg).

**Kein `bacpac` nötig:** Quelle und Ziel sind beide **SQL Server**, also genügt ein normales
`.bak` — um ein Vielfaches schneller. Der `SqlPackage`/bacpac-Weg der Microsoft-Doku gilt für
Tier-2-Umgebungen (Azure SQL) als Quelle, nicht für Onebox → Onebox.

### 8.1 Host-PC

- **RAM 32 GB**, davon **24–28 GB fest** der VM zuweisen. **Dynamischen Arbeitsspeicher aus** —
  der AOS verträgt Ballooning schlecht. 16 GB laufen, aber zäh.
- **NVMe-SSD, ~700 GB frei**: VHD-Teile, entpacktes VHD und `.bak` liegen zeitweise
  gleichzeitig auf der Platte.
- **Hyper-V-Rolle**; VM als **Generation 1** (die Onebox-VHDs sind Gen-1), 8 vCPU, Netzwerk
  über den `Default Switch` (Begründung in 8.10).
- Prüfpunkte abschalten: `Set-VM -Name <VM> -CheckpointType Disabled`
- Verschachtelte Virtualisierung braucht nur Commerce-POS → hier nicht nötig.

### 8.2 Auf der alten Box sichern — vor dem Abschalten

1. **AxDB sichern:**
   ```sql
   BACKUP DATABASE AxDB TO DISK='C:\Temp\AxDB_10.0.48_CAI1.bak'
     WITH COMPRESSION, INIT, STATS = 5;
   ```
   Die 10.0.48-VM hat **nur Laufwerk `C:`** (kein `D:`). AxDB belegt Stand 2026-12-19 rund
   5 GB, komprimiert wird das `.bak` etwa 1 GB — passt trotz knappem `C:` (~13 GB frei).
   Ordner `C:\Temp` vorher anlegen; das SQL-Dienstkonto braucht Schreibrecht darauf.
2. **Entra-App-ID notieren** aus `C:\AOSService\WebRoot\web.config` → Eintrag `Aad.Realm`
   (10.0.48-Box, Stand 2026-12-19: `71d055ef-64e3-4305-ab4c-0628520ca797`, ohne `spn:`).
   **Wichtigster Einzelschritt des ganzen Umzugs** — Begründung in 8.4.
3. **Backup-Ordner und Repo** nach §0 sichern. Die `d365fo-mcp\.env` dabei **mitnehmen**
   (enthält das Client-Secret, Ablage entsprechend schützen).
4. Optional: deutsche Label-Dateien aus
   `C:\AOSService\PackagesLocalDirectory\*\*\AxLabelFile\LabelResources\de\*.txt` sichern —
   dann steht die Label-Rückwärtssuche auf der neuen Box sofort bereit, ohne auf den Index zu
   warten.
5. ⚠️ **Eigene X++-Modelle:** Modellordner aus `PackagesLocalDirectory` mitnehmen. Fehlen auf
   der Zielbox die Metadaten zu einer **Tabellenerweiterung mit Daten**, löscht die
   Vollsynchronisierung die Spalten **samt Inhalt** — der einzige Schritt dieser Liste, der
   still zerstörend wirkt. Bei CAI1 als reinem Konfigurationsmandanten nicht relevant.

### 8.3 VHD beschaffen und VM bauen

1. LCS → **Shared asset library** → Asset-Typ **Downloadable VHD** → alle Teile der
   Zielversion herunterladen (z. B. alle Dateien, die mit „VHD - 10.0.49" beginnen).
   **Vorher prüfen, ob es sie überhaupt gibt** — nicht jede Version wird als VHD
   veröffentlicht. Falls nicht: nächstniedrigere nehmen und das Zielversions-Update anwenden,
   oder gleich Weg 2 aus 8.0.
2. Die heruntergeladene `.exe` ausführen, Lizenz bestätigen, VHD entpacken.
3. VM anlegen (Gen 1, „vorhandene virtuelle Festplatte verwenden"), starten, anmelden mit
   **`localadmin` / `pass@word1`**.

> **LCS-Zugang:** Der Projektanlage-Freeze vom 16.02.2026 betrifft nur das *Anlegen neuer*
> Projekte. Bestehende Projekte und die Shared Asset Library bleiben nutzbar.

### 8.4 Erstinbetriebnahme — hier liegt die Zeitersparnis

Neuere VHDs sind nach dem ersten Start **noch nicht lauffähig**: Der AOS braucht erst
Zertifikate und eine Entra-App-Registrierung.

1. Desktop-Verknüpfung **„Generate Self-Signed Certificates"** → **als Administrator
   ausführen**. Das Skript fragt eine **Application (client) ID** — hier die **ID aus 8.2
   Schritt 2** angeben.
2. `C:\AOSService\PackagesLocalDirectory\Bin\AdminUserProvisioning.exe` ausführen,
   **dieselbe Admin-E-Mail wie auf der alten Box**.
3. Verifikation: `https://usnconeboxax1aos.cloud.onebox.dynamics.com` öffnet sich und zeigt
   die leere Standard-Demoumgebung.

**Warum dieselbe App-ID:**

- Die Redirect-URIs der App zeigen auf genau diese URL — und **die Basis-URL ist bei jeder
  Onebox identisch**, also passen sie unverändert. `D365FO_BASE_URL` in der `.env` bleibt gleich.
- Das Client-Secret aus der gesicherten `.env` gilt weiter → **§6.1 entfällt**.
- Das Mapping in `SYSAADCLIENTTABLE` reist in der AxDB mit → **§6.2 entfällt**.

Mit einer **neuen** App-ID müssten Sie beides erneut erledigen und zusätzlich
`D365FO_CLIENT_ID` in der `.env` nachziehen.

### 8.5 Datenbank übernehmen

**Dienste stoppen**, sonst greift der AOS während Restore und Sync zu. Dienstnamen variieren
je Version, deshalb über die Anzeigenamen filtern:

```powershell
Stop-Service -Name W3SVC, DynamicsAxBatch -Force
Get-Service | Where-Object DisplayName -like '*Data Import Export Framework*' | Stop-Service -Force
Get-Service | Where-Object DisplayName -like '*Management Reporter*' | Stop-Service -Force
```

⚠️ Ein Neustart der VM startet diese Dienste wieder — zwischen Restore und Vollsync **nicht
neu starten**.

**Restore unter neuem Namen**, die frische AxDB bleibt als Rückfallebene stehen (entspricht
Microsofts Empfehlung „keep a copy of the existing AxDB … import under a new name"):

```sql
RESTORE FILELISTONLY FROM DISK='C:\Temp\AxDB_10.0.48_CAI1.bak';   -- logische Dateinamen ablesen
SELECT physical_name FROM sys.master_files WHERE DB_NAME(database_id)='AxDB';  -- Zielordner

RESTORE DATABASE AxDB_fromOld FROM DISK='C:\Temp\AxDB_10.0.48_CAI1.bak'
  WITH MOVE 'AXDBBuild_Data' TO '<Zielordner>\AxDB_fromOld.mdf',
       MOVE 'AXDBBuild_Log'  TO '<Zielordner>\AxDB_fromOld_log.ldf',
       RECOVERY, STATS = 5;
```

Die logischen Namen stammen aus dem `.bak`, also von der alten Box: dort `AXDBBuild_Data` /
`AXDBBuild_Log` (nicht `AxDB`/`AxDB_log`). Den Zielordner von der **neuen** Box nehmen — auf
der 10.0.48-VM war es `C:\Program Files\Microsoft SQL Server\MSSQL16.MSSQLSERVER\MSSQL\DATA`.

**Tauschen und die verwaiste SQL-Anmeldung reparieren** — `axdbadmin` hat auf der neuen Box
eine andere SID:

```sql
ALTER DATABASE AxDB SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
ALTER DATABASE AxDB MODIFY NAME = AxDB_Fresh;
ALTER DATABASE AxDB_Fresh SET MULTI_USER;
ALTER DATABASE AxDB_fromOld MODIFY NAME = AxDB;
GO
USE AxDB;
ALTER USER axdbadmin WITH LOGIN = axdbadmin;
```

**Vollsynchronisierung** — der Schritt, ohne den nichts funktioniert. Er hebt das Schema der
eingespielten Datenbank auf die Metadaten der neuen Version. Microsoft dazu ausdrücklich:
*„To ensure that imported data is compatible with the metadata, you must trigger a full
database synchronization from Visual Studio."*

Visual Studio **als Administrator** starten → **Extensions → Dynamics 365 → Synchronize
database** → Vollsynchronisierung. Dauer 30–90 Minuten, **nicht abbrechen**. (In älteren
VS-Versionen liegt das Menü `Dynamics 365` direkt in der Menüleiste.)

⚠️ **Variante ohne Visual Studio** — Parameter vor dem Lauf prüfen, **nicht verifiziert**;
das Passwort steht in `web.config` → `DataAccess.SqlPwd`:

```
C:\AOSService\PackagesLocalDirectory\Bin\Microsoft.Dynamics.AX.Deployment.Setup.exe ^
  --metadatadir C:\AOSService\PackagesLocalDirectory ^
  --bindir      C:\AOSService\PackagesLocalDirectory\Bin ^
  --sqlserver . --sqldatabase AxDB ^
  --sqluser axdbadmin --sqlpwd <aus web.config> ^
  --setupmode sync --syncmode fullall --isazuresql false
```

**Dienste starten und Admin ausrichten:**

```powershell
Start-Service -Name DynamicsAxBatch, W3SVC
iisreset
```

Danach `AdminUserProvisioning.exe` **noch einmal** laufen lassen — das richtet den
Admin-Datensatz der eingespielten Datenbank auf die `web.config` der neuen Box aus.

### 8.6 Nacharbeiten an der eingespielten Datenbank

Microsoft nennt diese Punkte ausdrücklich für eingespielte Datenbanken:

- **Batch-Server wieder in die Batch-Gruppen** aufnehmen — die Datenbank kennt noch den
  Rechnernamen der alten Box. Lesend prüfen und mit `hostname` vergleichen:
  ```sql
  SELECT SERVERID, MAXBATCHSESSIONS FROM SYSSERVERCONFIG;
  ```
  Korrektur über *Systemverwaltung → Einrichtung → Serverkonfiguration* — **nicht per SQL**
  (Regel „nur lesen" in `CLAUDE.md`).
- **Batch-Aufträge** auf Status *Wartend* setzen.
- **E-Mail-Versand und Integrationen** prüfen und bei Bedarf abschalten.
- **`DYNAMICSXREFDB` nicht übernehmen** — die Kreuzreferenzdatenbank gehört zu den Metadaten
  der neuen Version und wird dort neu aufgebaut. Nur `AxDB` wandert mit.
- **Dateianlagen** stichprobenartig öffnen, falls welche hinterlegt wurden.

### 8.7 Werkzeugkette

§1 bis §5 dieser Datei abarbeiten. Drei Abweichungen gegenüber einer frisch deployten Box:

- **§4 Quellcode-Index ist Pflicht, nicht optional** — `index.sqlite` der alten Box gehört zur
  alten Version und ist nach dem Versionswechsel falsch. Neu bauen.
- **VS Code und Claude Code installieren** — eine frische VHD hat beides nicht.
- **§1 PerfCounter-Fix** nur bei tatsächlichen Nummernkreis-Fehlern; auf einer neueren Version
  kann der Bug behoben sein.

### 8.8 Abnahme — zusätzlich zu §7

1. `d365fo_query_entities` auf `LegalEntities` → **der Mandant ist dabei** (CAI1).
2. Die gebuchte Probebuchung der Finanzbuchhaltung ist sichtbar (Beleg **und**
   Sachkontenumsätze).
3. Lagerortverwaltung: alle drei Lagerorte stehen weiter auf WMS, Artikel tragen die
   Nachverfolgungsdimensionsgruppe `Batch-Phy`. Der WMS-Bauplan darf nicht stillschweigend
   zurückgefallen sein.
4. Nummernkreis-Testbuchung mit `CAI1_`-Präfix erzeugt einen Beleg.
5. Eine Bestandsbuchung ansehen: Chargen und Ladungsträger sind vorhanden.

### 8.9 Zwei Risiken, ehrlich benannt

**Die Vollsynchronisierung holt nicht garantiert alles.** Microsofts dokumentierter Weg für
Entwicklungsumgebungen mit abweichender Binärversion ist genau dieser Sync — *„either a build
and a database synchronization (for a development environment), or a deployment"*. Er führt
aber **keine versionsspezifischen Datenupgrade-Skripte** aus, die beim regulären Paket-Update
mitlaufen. Für einen Konfigurationsmandanten ohne Fremdcode ist das praktisch unkritisch;
wenn hinterher etwas schief aussieht, ist das Nachfahren des Deployable Package der
Zielversion die Reparatur.

**Mehrere Versionssprünge auf einmal sind riskanter als einer.** 10.0.48 → 10.0.49 ist ein
Sprung und unproblematisch. Bei einer deutlich älteren Datenbank lieber einen Zwischenschritt
einlegen.

### 8.10 Gleiche VHD auf neuen Host — ohne Versionswechsel

> Weg 2 aus 8.0 **ohne** Update-Paket: Nur der Rechner wechselt, die VM bleibt dieselbe.
> Kein Restore, keine Vollsynchronisierung. Rechnername (`dvhd10048vm`) und Basis-URL bleiben
> gleich, deshalb gelten Entra-App, Zertifikate, Client-Secret, `.env`, `SYSSERVERCONFIG` und
> `index.sqlite` unverändert weiter. §6, `AdminUserProvisioning` und die Nacharbeiten aus 8.6
> entfallen.
>
> ⚠️ Geschrieben am 2026-12-19, **noch nicht durchlaufen**.

**Vorher in der VM: Windows-Testlizenz prüfen.** Die Onebox läuft auf Windows Server 2022
**Evaluation**. Nach Ablauf meldet `slmgr /xpr` „Notification mode", und Windows fährt
in diesem Zustand nach einiger Zeit selbst herunter. Stand 2026-12-19: abgelaufen, **5 Rearms**
übrig (`slmgr /dlv`). In einer Administrator-Konsole:

```powershell
slmgr /rearm
Restart-Computer
slmgr /xpr      # danach: Ablaufdatum ~180 Tage in der Zukunft
```

**Auf dem alten Host:**

1. Optional als Rückfallebene: AxDB-Backup und Backup-Ordner wie in 8.2 Schritt 1 und 3.
   `C:` in der VM ist knapp (150-GB-Platte, ~13 GB frei) — das `.bak` auf eine Freigabe oder
   externe Platte schreiben, nicht nach `C:`.
2. VM **normal herunterfahren**. Nicht *Speichern*: Ein gespeicherter Zustand lässt sich auf
   einem Host mit anderer CPU oft nicht fortsetzen.
3. ⚠️ **Prüfpunkte auflösen.** Gibt es welche, liegen die neuesten Daten in `.avhd`-/`.avhdx`-
   Dateien neben der VHD — wer nur die `.vhd` kopiert, verliert alles seit dem ersten
   Prüfpunkt. `.avhd`-Dateien **nie von Hand löschen oder umbenennen**, die Kette bricht.
   Stand 2026-12-19 (nach Löschen eines Prüfpunkts) hängen an `FinandOps10.0.48.vhd`
   (150 GB, voll ausgedehnt) **drei** `.avhd` mit zusammen ~143 GB, Prüfpunkte *Automatischer
   Prüfpunkt* (03.08.), *Initial Setup* (04.08.), *Mandant CAI1 initial* (19.08.); die VM
   schreibt in `…_2AA1DB1F-….avhd` — die ganze CAI1-Einrichtung steckt in der Kette. Löschen
   bei laufender VM geht, das Zusammenführen läuft im Hintergrund (Spalte *Status*). Prüfen —
   in **PowerShell als Administrator auf dem Host**, nicht in cmd und nicht in der VM:
   ```powershell
   Get-VMSnapshot -VMName <VM> | Select-Object Name, CreationTime, ParentSnapshotName
   (Get-VM <VM>).HardDrives.Path            # die gerade beschriebene Datei
   Get-VHD <Pfad von oben> | Select-Object Path, ParentPath
   ```
   Dann einer von zwei Wegen, VM jeweils **aus**:
   - **Zusammenführen** — erst alle Dateien auf eine externe Platte sichern, dann
     `Get-VMSnapshot -VMName <VM> | Remove-VMSnapshot`, warten, bis der Status *Wird
     zusammengeführt* verschwunden ist und nur noch die `.vhd` übrig bleibt. Die `.vhd` ist
     bereits 150 GB groß und wächst nicht weiter; am Ende sind rund 140 GB frei.
   - **Prüfpunkte behalten** — `Export-VM -Name <VM> -Path <Ziel>` nimmt die ganze Kette samt
     Prüfpunktbaum mit; auf dem neuen Host importieren.
4. **Hyper-V-Manager → Exportieren** (nimmt Konfiguration und Datenträger mit) oder nur die
   VHD-Datei kopieren. Prüfsumme auf beiden Seiten vergleichen:
   ```powershell
   Get-FileHash <Pfad>\*.vhd -Algorithm SHA256
   ```

**Auf dem neuen Host** (Anforderungen wie 8.1):

1. Hyper-V-Rolle aktivieren.
2. VM **importieren** (Option „Kopieren — neue eindeutige ID") oder neu anlegen:
   **Generation 1**, „vorhandene virtuelle Festplatte verwenden".
3. **Netzwerkadapter an den `Default Switch` hängen** (VM-Einstellungen → Netzwerkkarte).
   Der Switch des alten Hosts existiert hier nicht, die VM hat sonst kein Netz. Beim Umzug am
   2026-12-26 lief die VM erst nach dem Wechsel auf den `Default Switch` mit Internet und
   D365-Zugriff. Der `Default Switch` arbeitet per NAT über die jeweils aktive Verbindung des
   Hosts, auch über WLAN — ein externer Switch muss dagegen an den richtigen physischen
   Adapter gebunden sein und macht auf WLAN-Adaptern oft Probleme. Einschränkung: Die
   VM-Adresse wechselt mit jedem Host-Neustart; für die Onebox egal, weil D365, SQL und
   MCP-Server alle innerhalb der VM laufen. Erst wenn der Host oder ein anderes Gerät die VM
   unter fester Adresse erreichen soll, braucht es einen externen Switch.
4. Arbeitsspeicher **fest**, dynamischen Arbeitsspeicher aus. Bisher waren knapp 12 GB
   zugewiesen; wenn der Host es hergibt, 24–28 GB.
5. Prüfpunkte **und automatische Prüfpunkte** abschalten:
   `Set-VM -Name <VM> -CheckpointType Disabled -AutomaticCheckpointsEnabled $false`.
   Hyper-V unter Windows 10/11 legt sonst bei **jedem Start** einen Prüfpunkt an — auf dem
   neuen Notebook entstand so eine zweite `.avhd`, das Laufwerk lief voll, die VM ging in
   *Angehalten – kritisch* (2026-12-27).
6. Hängt die VM doch an einer `.avhd`-Kette und das Zusammenführen scheitert (Prüfpunkte
   weg, Dateien noch da): VM **aus**, dann manuell — die Kette in einem Durchgang in die Basis
   und die VM wieder an die Basis hängen. Bei **fester** Basis (`Get-VHD … VhdType = Fixed`)
   braucht das kaum zusätzlichen Platz.
   ```powershell
   Get-ChildItem <Ordner>\*.avhd | ForEach-Object { Get-VHD $_.FullName | Select-Object Path, ParentPath }
   Merge-VHD -Path "<neueste>.avhd" -DestinationPath "<Basis>.vhd"
   Get-VMHardDiskDrive -VMName <VM> | Set-VMHardDiskDrive -Path "<Basis>.vhd"
   ```
   Vorher die Kette per `ParentPath` bestätigen — welche Datei die VM benutzt, zeigt
   `(Get-VM <VM>).HardDrives.Path`. Nie eine `.avhd` verschieben, die als `ParentPath` auftaucht.
   **Direkt in die Basis zusammenführen, nicht Stufe für Stufe:** `-DestinationPath` darf
   mehrere Ebenen höher liegen (Microsoft: „merges all data from Child4 and Child3 up to
   Child2"). Das automatische Zusammenführen von Hyper-V schrieb dagegen in die mittlere
   `.avhd` — die ist dynamisch, wuchs und ließ das Laufwerk volllaufen. Die `.avhd`-Dateien
   werden von `Merge-VHD` **nicht gelöscht**, sind danach aber ungültig: erst nach
   erfolgreichem Start an der Basis von Hand löschen.

**Erster Start:**

1. Anmelden, einmal `iisreset`, dann
   `https://usnconeboxax1aos.cloud.onebox.dynamics.com/?cmp=CAI1` öffnen.
2. MCP: `d365fo_test_connection`, danach CAI1 lesend abfragen.
3. Abnahme wie 8.8 (Probebuchung, drei Lagerorte auf WMS, Chargen und Ladungsträger).

**Host ohne Hyper-V** (Windows Home, VMware, VirtualBox): Die VHD läuft grundsätzlich auch
dort, braucht aber Treiber- und Netzwerkanpassungen. Wenn möglich bei Hyper-V bleiben.

### 8.11 Alte VHD mitnehmen und auf 10.0.50 updaten

> **Gewählter Weg für den Notebook-Wechsel** (Festlegung 2026-12-19): Weg 2 aus 8.0 — die
> 10.0.48-VHD wandert per 8.10 auf den neuen Host und wird dort per Service Update auf
> 10.0.50 gehoben. Keine Datenübernahme, das Paket bringt die Datenupgrade-Skripte mit
> (anders als Weg 1, siehe 8.9).
>
> **Prüfpunkt-Panne (2026-12-27):** Der Update selbst lief ohne Befund. Was schiefging, lag
> an den Prüfpunkten: Prüfpunkt „vor Update" gelöscht → Zusammenführen in die *mittlere*,
> dynamische `.avhd` → Host-Laufwerk voll; dazu legte Hyper-V beim nächsten Start einen
> automatischen Prüfpunkt an → VM *Angehalten – kritisch* bei 0 Byte frei. Gelöst mit hartem
> Ausschalten und `Merge-VHD` direkt in die feste Basis (8.10 Schritt 6) — lief mit 400 MB
> frei durch. **Lehre:** Auf einem Notebook ohne Platzreserve statt Prüfpunkt lieber nur das
> AxDB-Backup als Rückfallebene; automatische Prüfpunkte vor dem ersten Start abschalten.
>
> ✅ **Durchlaufen am 2026-12-26/27** — Ergebnis Anwendung 10.0.50 (Build 10.0.2919.42),
> Plattform Update74 (7.0.8358.21), CAI1 vollständig. Befunde des Laufs in der
> Änderungshistorie (§10). Quelle des Updateablaufs:
> [Install deployable packages from the command line](https://learn.microsoft.com/dynamics365/fin-ops-core/dev-itpro/deployment/install-deployable-package).

**Zeitpunkt.** Laut [Service update availability](https://learn.microsoft.com/dynamics365/fin-ops-core/dev-itpro/get-started/public-preview-releases):

| Version | GA (Self-Update) | Supportende |
|---|---|---|
| 10.0.48 | 05.06.2026 | **16.02.2027** |
| 10.0.50 | **22.12.2026** | 20.08.2027 |

Vor dem GA-Termin gibt es 10.0.50 nur als Vorschau — auf die GA-Version warten. Service
Updates sind kumulativ, der Sprung über 10.0.49 hinweg ist üblich.

**Zwei Abhängigkeiten, die die Reihenfolge erzwingen:**

- **Platz:** `C:` in der VM hat ~13 GB frei (150-GB-Platte, voll belegt). Paket entpacken
  und die Sicherungen des Runbooks brauchen ein Vielfaches — das Update bräche mittendrin ab.
  Die Platte muss auf dem neuen Host **vergrößert** werden.
- **Prüfpunkte:** Eine Platte mit Prüfpunkten lässt sich nicht vergrößern. Die Kette aus 8.10
  Schritt 3 muss also **zusammengeführt** werden, Export mit Prüfpunkten scheidet aus.

**Ablauf:**

1. **Umzug nach 8.10** — Rearm, VM aus, alle Dateien extern sichern, Prüfpunktunterstruktur
   löschen (Zusammenführen abwarten), `.vhd` kopieren, Prüfsumme, VM auf neuem Host anlegen.
2. **Platte vergrößern** — VM aus, PowerShell als Administrator auf dem Host:
   ```powershell
   Resize-VHD -Path "<Pfad>\FinandOps10.0.48.vhd" -SizeBytes 250GB
   ```
   In der VM: Datenträgerverwaltung (`diskmgmt.msc`) → `C:` → **Volume erweitern**.
3. **Auf 10.0.48 abnehmen** (8.8) — *vor* dem Update, damit ein späterer Fehler eindeutig dem
   Update oder dem Umzug zuzuordnen ist.
4. **Rückfallebene:** AxDB-Backup nach 8.2 Schritt 1, mit `RESTORE VERIFYONLY` prüfen und
   **aus der VM auf den Host kopieren** (erweiterte Sitzung, Kopieren und Einfügen).
   **Keinen Prüfpunkt** anlegen, wenn auf dem Host-Laufwerk nicht mindestens die Größe der
   Basis-`.vhd` frei ist — Löschen des Prüfpunkts führt sonst in die Panne aus dem Kopf
   dieses Abschnitts. Mit genug Platz ist ein Prüfpunkt „vor Update 10.0.50" zusätzlich
   möglich; dann nach dem Update bei **ausgeschalteter** VM löschen und das Zusammenführen
   abwarten, bei Problemen 8.10 Schritt 6.
5. **Paket holen:** LCS → Shared asset library → **Software deployable package** →
   Service-Update-Paket 10.0.50 (genauen Namen dort ablesen). In der VM nach `C:\Temp\`
   (kein Benutzerordner), Rechtsklick → Eigenschaften → **Zulassen**, dann entpacken.
6. **Installieren** — im entpackten Ordner, PowerShell als Administrator. Vorher
   **`DefaultTopologyData.xml` anpassen**: `<Name>` = Rechnername, `<ServiceModelList>` = alle
   Dienste, die `.\AXUpdateInstaller.exe list` als installiert meldet (Details in der
   Änderungshistorie vom 2026-12-26). Visual Studio schließen. Dann:
   ```powershell
   .\AXUpdateInstaller.exe generate -runbookid="OneBoxDev" -topologyfile="DefaultTopologyData.xml" -servicemodelfile="DefaultServiceModelData.xml" -runbookfile="OneBoxDev-runbook.xml"
   .\AXUpdateInstaller.exe import -runbookfile="OneBoxDev-runbook.xml"
   .\AXUpdateInstaller.exe list
   .\AXUpdateInstaller.exe execute -runbookid="OneBoxDev"
   ```
   Dauer: mehrere Stunden, VM dabei **nicht neu starten**. Manuelle Schritte im Runbook
   erledigen und mit `-setstepcomplete=<Nr>` quittieren; gescheiterte Schritte mit
   `execute -runbookid="OneBoxDev" -rerunstep=<Nr>` wiederholen. Synchronisierungsfehler stehen
   in `C:\AOSService\Scripts\dbsync.error.txt`. Runbook danach exportieren und außerhalb der VM
   aufheben:
   ```powershell
   .\AXUpdateInstaller.exe export -runbookid="OneBoxDev" -runbookfile="OneBoxDev-runbook.xml"
   ```
7. **Nacharbeiten:**
   - §4 **Quellcode-Index neu bauen** — der alte gehört zu 10.0.48.
   - §1 **PerfCounter-Fix** prüfen — das Update kann die gepatchten DLLs ersetzen; erst bei
     tatsächlichen Nummernkreis-Fehlern erneut anwenden.
   - Kein Build nötig: CAI1 hat keine eigenen X++-Modelle. Die VS-Entwicklungswerkzeuge
     aktualisiert das Paket selbst.
   - Versionsangaben in `CLAUDE.md` (Abschnitt *Umgebung*) nachziehen.
8. **Abnahme** wie 8.8 wiederholen; falls in Schritt 4 doch ein Prüfpunkt angelegt wurde,
   ihn erst danach löschen.

---

## 9. Cloud-Testumgebung (Trial) — vorbereitet, nicht gestartet

> **Stand 2026-12-29: zurückgestellt, keine Zeit.** Adminrolle ist vergeben, das Testangebot
> war im Bestellvorgang geöffnet, wurde aber **nicht abgeschlossen**. Es läuft keine Frist.
> Weiter bei 9.2 Schritt 1.

### 9.1 Wozu und welcher Typ

Auf der Onebox nicht nutzbar: Planungsoptimierung (nur Tier 2 oder höher) sowie laut Microsoft
Copilot/Agents, ERP-MCP-Server, Business Skills und Work IQ. Dass die lokale VHD darunter fällt,
ist aus dem Ausschluss cloudgehosteter Entwicklungsumgebungen abgeleitet.

| | Trial (abonnementbasiert) | Unified Developer Environment (UDE) |
|---|---|---|
| Lizenz | kostenlose Testlizenz | gekaufte Lizenz (Finance/SCM) oder Partner Sandbox |
| X++-Entwicklung | nein | ja |
| Planungsoptimierung | ja, ausdrücklich enthalten | nicht geprüft |
| ERP-MCP-Server, Business Skills | **ungeklärt** — in den Voraussetzungen stehen nur Tier 2+ und UDE | ja |

Vorgesehen ist zuerst der **Trial**. Eine UDE entsteht nur per PowerShell-Vorlage oder
Provisioning App mit `DevToolsEnabled=true`; der Typ ist nachträglich nicht änderbar.

**CAI1 zieht nicht mit:** Cloudgehostete Umgebungen lassen sich nicht in Unified-Umgebungen
kopieren, für eine lokale VHD ist kein Weg bekannt. CAI1 müsste neu aufgebaut werden.

### 9.2 Ablauf

Erledigt: Der D365-Admin-Benutzer der Onebox (`<benutzer>@<tenant>.onmicrosoft.com`) ist seit
2026-12-29 **Globaler Administrator** des Mandanten.

1. **Testlizenz:** [admin.microsoft.com](https://admin.microsoft.com/) → Marketplace →
   **Dynamics 365 Supply Chain Management Trial** (0,00 EUR, 25 Lizenzen, **1 Monat**).
   Finance nicht zusätzlich nötig, beide Vorlagen installieren dieselben Anwendungen.
   Anschrift der Organisation und eine Zahlungsmethode sind Pflicht; laut Bestellseite dient
   sie nur der Identitätsprüfung und wird nicht belastet.
2. **Lizenz zuweisen:** Benutzer → Aktive Benutzer → Lizenzen und Apps; danach neu anmelden.
3. **Umgebung:** [Power Platform Admin Center](https://admin.powerplatform.microsoft.com/) →
   Verwalten → Umgebungen → Neu. Typ **Testversion (abonnementbasiert)**,
   **Dynamics 365-Apps aktivieren = Ja** (später nicht änderbar), Vorlage **Supply Chain
   Management (Preview)**, Name und URL-Hostname höchstens 19 Zeichen. Dauer etwa 1 Stunde.

**Vor dem Start klären**, weil der Monat ab Abschluss läuft: Was wird ausprobiert, und welche
CAI1-Daten braucht es dafür? Verlängerung ist laut Microsoft bei abonnementbasierten Trials
möglich, für dieses Angebot aber nicht bestätigt — mit einem Monat planen.

### 9.3 Stolpersteine

- **„Login is not supported for consumer users":** Anmeldung mit privatem Microsoft-Konto. Das
  M365 Admin Center verlangt das `…onmicrosoft.com`-Konto; InPrivate-Fenster verwenden.
- **„Your account doesn't have permission":** Dem Konto fehlte die Adminrolle. Das private Konto,
  mit dem Azure eingerichtet wurde, konnte sie im [Azure-Portal](https://portal.azure.com/)
  vergeben: Microsoft Entra ID → Benutzer → Zugewiesene Rollen → Zuweisungen hinzufügen.
- **„Jetzt testen" ausgegraut, „Zahlungsinformationen konnten nicht geladen werden":** noch
  ungelöst. Es fehlten Anschrift und Zahlungsmethode; hilft das Nachtragen nicht, eigenes
  Browserprofil statt InPrivate versuchen (blockierte Drittanbieter-Cookies).
- **Den Mandanten nicht löschen oder umbauen:** Onebox-Anmeldung und `d365fo`-MCP hängen daran.
  Das private Konto als Ersatzzugang behalten.
- **Offen:** MFA für das neue Administratorkonto einrichten (Stand unbekannt) oder die Rolle bis
  zum Start wieder entziehen.

Quellen: [Unified admin trials](https://learn.microsoft.com/power-platform/admin/unified-experience/admin-trials) ·
[Umgebung per Vorlage](https://learn.microsoft.com/power-platform/admin/unified-experience/tutorial-deploy-new-environment-with-erp-template) ·
[ERP-MCP-Voraussetzungen](https://learn.microsoft.com/dynamics365/fin-ops-core/dev-itpro/copilot/copilot-mcp#prerequisites) ·
[Kopierszenarien](https://learn.microsoft.com/power-platform/admin/unified-experience/tutorial-copy-lifecycle-services-environment-unified-environment#different-copy-or-restore-scenarios)

---

## 10. Änderungshistorie

**2026-12-29** — §9 „Cloud-Testumgebung (Trial)" ergänzt: Adminrolle vergeben, Testversion
gefunden, aber nicht gestartet. Historie von §9 auf §10 verschoben.

**2026-12-26** — Erster Teildurchlauf von §8.10 auf dem neuen Notebook: VM ohne Netz, bis der
Adapter auf den `Default Switch` umgestellt war. §8.10 Schritt 1/3 entsprechend korrigiert
(`Default Switch` statt externem Switch). §8.11 Schritte 1–3 erledigt: Platte auf 250 GB
vergrößert (114 GB frei), Testlizenz bis 17.06.2027 verlängert, VM mit 16 GB RAM / 8 vCPU.
Abnahme auf 10.0.48 bestanden: CAI1 per OData lesbar (erster `d365fo_test_connection` nach
Kaltstart `false`, Wiederholung `true`), Journal `CAI1-000001` gebucht, 9 Hauptbuchbelege,
`FERT`/`ROH`/`WIP` auf WMS, alle 10 Artikel `Batch-Phy`, 11 Chargen, 14 Ladungsträger,
10 Bestandszeilen, Batch-Server `dvhd10048vm` unverändert.

**2026-12-26** — §8.11 Schritte 4–6 durchlaufen, **Update auf 10.0.50 erfolgreich**
(Anwendung 10.0.50, Plattform 7.0.8358.21, Build 10.0.2919.42). Erkenntnisse:
- AxDB-Backup vor dem Update: 15 s, 1,81 GB, `RESTORE VERIFYONLY` gültig.
- Paket `FinanceAndOperations_10.0.2919.42_Application.zip` (6 GB, Typ
  `PlatAppBinaryHotfixPackage`) war per Zone.Identifier gesperrt → `Unblock-File`. Entpacken
  mit `tar.exe -xf` in 83 s (7,8 GB, 17.380 Dateien); `Expand-Archive` ist dafür zu langsam.
- **`DefaultTopologyData.xml` muss angepasst werden** — ab Werk steht dort `localhost` mit nur
  `AOSService`/`DevToolsService`. Rechnername (`$env:COMPUTERNAME`) und alle Dienste aus
  `AXUpdateInstaller.exe list` eintragen: ALMService, AOSService, BIService, DevToolsService,
  DIXFService, MROneBox, PerfSDK, ReportingService. Runbook danach: 44 Schritte plus
  Rückbauschritte.
- DB-Sync (Schritt 20) lief ohne Fehler; das Sync-Log meldet entfernte Tabellen — nur
  Test-/Beispieltabellen (`Aif…Test…`, `Xpp…Test…`), keine CAI1-Daten.
- **Schritt 25 (VSIX der Entwicklerwerkzeuge) scheiterte** mit „Cannot create a stable subkey
  under a volatile parent key" (Log `%TEMP%\dd_VSIXInstaller_*.log`), nachdem die neue
  Erweiterung schon eingetragen war. `execute -runbookid="OneBoxDev" -rerunstep=25` lief ohne
  Neustart durch und führte die Schritte 26–44 gleich mit aus.
- `BIService` bleibt auf 7.0.7996.43 — der Runbook enthält dafür keinen Updateschritt.
- Nach dem Update: erste MCP-Aufrufe `false`/Versionsfehler (AOS kalt), nach einer
  OData-Abfrage beide grün. Abnahme wie vor dem Update bestanden.
- 2026-12-27: Quellcode-Index neu gebaut (§4) in 30 s — 245.346 Elemente statt 239.747,
  +2.861 Klassen, +481 Tabellen, neues Paket `CostEngine`, keines entfallen. Alter Index als
  `d365-source-index\index_10.0.48.sqlite` aufgehoben (löschbar, sobald nicht mehr gebraucht).

**2026-12-19** — §8.11 „Alte VHD mitnehmen und auf 10.0.50 updaten" ergänzt: gewählter Weg
für den Notebook-Wechsel. Enthält GA-/Supportende-Termine, Plattenvergrößerung (erzwingt
Zusammenführen der Prüfpunkte), Abnahme vor dem Update, `AXUpdateInstaller`-Ablauf und
Nacharbeiten. Noch nicht durchlaufen.

**2026-12-19** — §8.10 „Gleiche VHD auf neuen Host" ergänzt (Anlass: Umzug der bestehenden
10.0.48-VM auf ein anderes Notebook ohne Versionswechsel). Enthält Rearm der abgelaufenen
Windows-Testlizenz, Prüfpunkt-Falle (`.avhdx`), Export/Import mit Switch-Neuzuordnung und
Erststart-Prüfung. Noch nicht durchlaufen. Außerdem §8.2/§8.5 an die echte Box angepasst:
kein Laufwerk `D:`, logische Dateinamen `AXDBBuild_Data`/`AXDBBuild_Log`, Entra-App-ID notiert.

**2026-10-25** — §8 „Umzug auf eine neue Box mit Datenübernahme" ergänzt (Anlass: Wechsel
auf neuen Host-PC mit 10.0.49-VHD bei gleichem Datenbestand). Enthält Host-Anforderungen,
VHD-Erstinbetriebnahme mit **derselben** Entra-App-ID (spart §6.1 und §6.2), AxDB-Restore
per `.bak` plus Vollsynchronisierung, Nacharbeiten und CAI1-Abnahmeliste. Noch nicht
durchlaufen — beim ersten Durchlauf korrigieren. Historie von §8 auf §9 verschoben.

**2026-08-31** — Ablage nach GitHub (`Peter4Fischer/onebox-cai1`, privat). Ergänzt:
- `.gitignore`: `.env`, `.venv\`, `index.sqlite` (89 MB) und das `.msixbundle` (124 MB, über
  GitHubs Grenze) bleiben draußen — Hinweis dazu im Kopfblock sowie in §2.3, §4 und §5
- `d365fo-mcp\.env.example` als Vorlage angelegt, damit nach einem Clone erkennbar ist,
  welche Variablen der MCP-Server erwartet

**2026-08-17** — Durchlauf auf frischer 10.0.48-Onebox. Ergänzt:
- §2.0 Python-Installation (frische Box hat weder Python noch winget)
- §2.1 **`mcp==1.29.0` pinnen** — der einzige Punkt, der das Setup komplett blockiert
- §2.2 konkrete Fundstelle + Kontrollbefehl für den Update/Delete-Patch
- §2.6/§2.7 403-vs-Timeout-Diagnose und gestaffelte Fehlersuche
- Pfade auf frei wählbaren Basisordner umgestellt; `*.ps1` nutzen jetzt `$PSScriptRoot`
- `d365fo-mcp\README.md` und `test-prompt.md` waren doppelt UTF-8-kodiert (Mojibake) —
  repariert. Beim Bearbeiten dieser Dateien auf UTF-8 achten.
