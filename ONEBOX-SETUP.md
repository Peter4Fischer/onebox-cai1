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
> Zuletzt aktualisiert: 2026-08-17 (Onebox 10.0.48).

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
  externen Interface setzen (zuletzt „Ethernet 3"), interner `172.27.32.1` als Fallback.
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

## 8. Änderungshistorie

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
