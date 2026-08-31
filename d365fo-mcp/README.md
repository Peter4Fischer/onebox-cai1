# D365 F&SCM Onebox — MCP-Integration

Ziel: D365-Daten **und Buchungsprozesse** (Bestellung bestätigen, Produktzugang, Rechnung,
Journale) für einen Agenten/Claude Code aufrufbar machen. Reines OData-CRUD reicht dafür
nicht — Buchungen brauchen **OData Actions** oder **JSON-Custom-Services**, die die
X++-Buchungsklassen aufrufen. Beides liefert der hier eingerichtete MCP-Server.

Stand: 2026-07-01 · Umgebung: lokale Onebox (VM `<vm-name>`) · D365-Version **10.0.48**

---

## Warum nicht der offizielle Microsoft-MCP-Server?
Microsoft hat einen offiziellen **Dynamics 365 ERP MCP-Server** (Form-/Action-/Data-Tools,
kann Buchungen). Der ist aber **nicht** auf einer lokalen Onebox nutzbar — er verlangt
**Tier 2+ oder eine Unified Developer Environment** (nicht CHE). Deshalb nutzen wir hier den
Community-MCP-Server `d365fo-client`, der direkt über OData + JSON-Services läuft und
onebox-tauglich ist. Falls die Umgebung je auf Tier 2/UDE wandert, ist der offizielle Server
der Zielzustand (siehe „Nächste Schritte").

## Architektur
```
Claude Code  --stdio-->  start-d365fo-mcp.ps1  -->  d365fo-fastmcp-server (venv)
                              (lädt .env)                    |
                                                             |  HTTPS + OAuth2 (Client Credentials)
                                                             v
                                          https://<onebox-name>.cloud.onebox.dynamics.com/
                                          (OData /data  +  JSON /api/services)
```

## Dateien
| Datei | Zweck |
|---|---|
| `C:\Users\localadmin\Desktop\VibeConfig\Onebox-Backup-Template\d365fo-mcp\.venv` | Isolierte Python-3.13-Umgebung, Pakete `d365fo-client 0.3.7` + `mcp 1.29.0` (gepinnt, s. Stolperstein 4) |
| `C:\Users\localadmin\Desktop\VibeConfig\Onebox-Backup-Template\d365fo-mcp\.env` | Konfiguration **inkl. Secret** — ACL-gehärtet (nur SYSTEM/Administrators/localadmin) |
| `C:\Users\localadmin\Desktop\VibeConfig\Onebox-Backup-Template\d365fo-mcp\start-d365fo-mcp.ps1` | Wrapper: lädt `.env` → Env-Vars, startet den Server via stdio |
| `C:\Users\localadmin\Desktop\VibeConfig\Onebox-Backup-Template\.mcp.json` | Registriert den MCP-Server `d365fo` in Claude Code (projekt-scoped) |
| `C:\Users\localadmin\Desktop\VibeConfig\Onebox-Backup-Template\Fix-PerfCounters.ps1` | Separater Fix für den PerfCounter-Bestellfehler |

## Konfiguration (.env)
| Variable | Wert / Hinweis |
|---|---|
| `D365FO_BASE_URL` | `https://<onebox-name>.cloud.onebox.dynamics.com/` — **Trailing-Slash zwingend** (s. u.) |
| `D365FO_TENANT_ID` | `<TENANT-ID>` (`<tenant>.onmicrosoft.com`) |
| `D365FO_CLIENT_ID` | `<CLIENT-ID>` (= AOS-App aus web.config `Aad.Realm`) |
| `D365FO_CLIENT_SECRET` | Client-Secret der App (aus Entra) |
| `D365FO_VERIFY_SSL` | `false` (Onebox nutzt Self-Signed-Zertifikat) |

## Voraussetzung in D365 (bereits erledigt)
Die App-ClientId muss unter **System administration → Setup → Azure Active Directory
applications** einem D365-User zugeordnet sein. Hier gemappt auf **User `Admin`**
(SystemAdministrator = Vollzugriff, für Dev/Test). Ohne dieses Mapping → HTTP **403**
(Token gültig, aber keine Autorisierung). Später auf eine schmale Rolle eingrenzbar.

## Stolpersteine (wichtig!)
1. **Trailing-Slash:** `d365fo-client` behandelt die URL *ohne* `/` am Ende als seinen
   Platzhalter-Default und schaltet dann in den Modus `profile_only` → **ignoriert die
   Client-Credentials**. Mit `/` am Ende → Modus `client_credentials`. Die `.env`-URL muss
   also auf `/` enden. HTTP-Aufrufe funktionieren mit Slash normal.
2. **Encoding:** Der Server gibt Emojis (✅/❌) aus. Ohne `PYTHONUTF8=1` crasht die
   Windows-Konsole („charmap codec can't encode"). Der Wrapper setzt das bereits.
3. **DNS:** Die Box löste anfangs keine öffentlichen Namen auf. Fix: `8.8.8.8` als primärer
   DNS auf Interface „Ethernet 3" (interner `172.27.32.1` als Fallback). Revert:
   `Set-DnsClientServerAddress -InterfaceAlias 'Ethernet 3' -ServerAddresses '172.27.32.1'`.
4. **`mcp`-Version pinnen (seit 2026-08-17):** `d365fo-client 0.3.7` deklariert `mcp` ohne
   Versionsgrenze. pip installiert deshalb `mcp 2.0.0`, wo `mcp.server.fastmcp` entfernt
   wurde → der Server startet gar nicht (`ModuleNotFoundError: No module named
   'mcp.server.fastmcp'`). Nach jedem `pip install`/Neuaufbau der venv sicherstellen:
   `.venv\Scripts\pip.exe install "mcp==1.29.0"`.
5. **403 sieht aus wie ein Timeout:** Fehlt das D365-User-Mapping der ClientId, hängen
   Entity-Endpoints (`/data/LegalEntities`) bis ins Timeout. Nur der Service-Root `/data`
   antwortet schnell mit **403**. Zum Diagnostizieren immer erst `/data` testen.

## Aktivierung in Claude Code
1. Claude Code im Projektordner `C:\Users\localadmin\Desktop\VibeConfig\Onebox-Backup-Template` **neu starten**.
2. Nachfrage zum projekt-scoped MCP-Server **`d365fo`** bestätigen.
3. Danach stehen 49 `d365fo_*`-Tools bereit (u. a. `d365fo_call_action`,
   `d365fo_call_json_service`, `d365fo_search_actions`, Entity-CRUD, `d365fo_execute_sql_query`).

Der Server lädt **nicht** in eine bereits laufende Session — Neustart nötig.

## Verbindung testen (ohne Claude)
```powershell
$env:PYTHONUTF8='1'
# .env laden und CLI-Test:
Get-Content 'C:\Users\localadmin\Desktop\VibeConfig\Onebox-Backup-Template\d365fo-mcp\.env' | % { if ($_ -match '^\s*([^#][^=]*?)\s*=\s*(.*?)\s*$'){ [Environment]::SetEnvironmentVariable($matches[1],$matches[2]) } }
& 'C:\Users\localadmin\Desktop\VibeConfig\Onebox-Backup-Template\d365fo-mcp\.venv\Scripts\d365fo-client.exe' --auth-mode explicit test
```
Erwartet: `✅ OData API connection successful` / `✅ Metadata API connection successful`.

## Client-Secret rotieren (ohne Klartext im Chat)
1. Entra-Portal → App `<CLIENT-ID>-…` → **Certificates & secrets** → **New client secret** → Wert kopieren.
2. Altes Secret dort **löschen** (das im Chat exponierte).
3. Helfer-Skript **ausführen** (nicht zeilenweise einfügen!) — es fragt verdeckt ab und
   schreibt in `.env`. Bei der Abfrage nur den Secret-Wert einfügen, einmal Enter:
```powershell
& 'C:\Users\localadmin\Desktop\VibeConfig\Onebox-Backup-Template\d365fo-mcp\set-secret.ps1'
```
   Alternativ: `notepad 'C:\Users\localadmin\Desktop\VibeConfig\Onebox-Backup-Template\d365fo-mcp\.env'` und die Zeile
   `D365FO_CLIENT_SECRET=` direkt bearbeiten (kein Leerzeichen/keine Anführungszeichen).
4. Verbindung testen (siehe oben).

> Hinweis: Das komplette mehrzeilige Snippet auf einmal in eine interaktive PowerShell
> einzufügen scheitert — `Read-Host` verschluckt dann die Folgezeilen. Immer das Skript
> ausführen oder Notepad nutzen.

## Nächste Schritte (das eigentliche Buchungsthema)
- Mit `d365fo_search_actions` prüfen, ob für den Buchungsprozess (z. B. PO-Bestätigung)
  bereits eine **Standard-OData-Action** existiert.
- Falls nicht: Buchungslogik als **`ICustomAPI`-AI-Tool-Klasse** in X++ bauen
  (`PurchFormLetter` für PO-Confirmation/Product receipt/Invoice, `SalesFormLetter`,
  `LedgerJournalCheckPost`). Läuft lokal als JSON-Service **und** wäre später automatisch als
  MCP-Action-Tool nutzbar, falls die Umgebung auf Tier 2/UDE wechselt — kein Wegwerf-Code.

