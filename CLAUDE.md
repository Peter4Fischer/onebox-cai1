# D365 F&SCM Onebox — Mandant CAI1

## Worum es geht

Aufbau des Mandanten **CAI1** als Produktionsmandant für die **prozessorientierte Fertigung von Klebstoffen** (Prozessfertigung, nicht diskret). Grundlage ist ein eigens angelegter **SKR04**-Kontenrahmen.

Die Finanzbuchhaltung steht und ist durch eine gebuchte Probebuchung verifiziert. Der Logistik- und Produktionsteil wird gerade aufgebaut.

Aktueller Stand im Detail: **`docs/mandant-cai1.html`** — dort stehen alle angelegten Objekte, offene Punkte und Stolpersteine. Bei Änderungen am Mandanten diese Datei mitpflegen (sie ist zusätzlich als Artifact veröffentlicht).

Je Ausbauthema liegt ein eigener Bauplan daneben, gleicher Aufbau, gleiches Stilbild: **`docs/wms-cai1.html`** (Lagerortverwaltung, umgesetzt — alle drei Lagerorte und alle Artikel stehen auf WMS) und **`docs/masterplanning-cai1.html`** (Produktprogrammplanung, Festlegungen getroffen, Umsetzung offen). Was ein Bauplan abgearbeitet hat, gehört nach `docs/mandant-cai1.html`.

Umgebungs- und Werkzeug-Setup: **`ONEBOX-SETUP.md`** (Backup/Restore, MCP-Server, PerfCounter-Fix, manuelle Schritte).

## Umgebung

- `https://usnconeboxax1aos.cloud.onebox.dynamics.com/` — App 10.0.50, Plattform 7.0.8358.21 (Build 10.0.2919.42; am 2026-12-26 per Service Update von 10.0.48 gehoben)
- MCP `d365fo` — OData-Zugriff auf Entitäten, Metadaten, Enums, Labels
- MCP `microsoft-learn` — offizielle Doku
- `d365-source-index/index.sqlite` — 245.346 indizierte X++-Quellcode-Elemente (Stand 10.0.50, gebaut 2026-12-27)

## Nicht raten — nachschlagen

Die häufigste Zeitverschwendung in diesem Projekt war geratenes Wissen über Menüpfade, Feldnamen und Enum-Werte. Für all das gibt es verlässliche Quellen.

**Menüpunkte, Formulare, Labels, Enums → Quellcode-Index.** Beispiel: Die Ledger-Seite ist `mi=Ledger` (nicht `LedgerSetup`).

```bash
PY="./d365fo-mcp/.venv/Scripts/python"
$PY -c "
import sqlite3
con = sqlite3.connect('d365-source-index/index.sqlite')
for r in con.execute(\"SELECT name, package, path FROM elements WHERE type='AxMenuItemDisplay' AND name LIKE '%Ledger%' LIMIT 20\"):
    print(r)
"
```

Tabelle `elements(type, name, model, package, path)`; `type` ist der Ordnername (`AxClass`, `AxTable`, `AxForm`, `AxMenuItemDisplay`, `AxEnum`, `AxLabelFile` …). Über `path` die XML lesen, um Ziel-Form, Label-ID oder Enum-Werte zu bestimmen.

Seite direkt öffnen, ohne Menünavigation:
`https://usnconeboxax1aos.cloud.onebox.dynamics.com/?cmp=CAI1&mi=<MenuItem>`

**Meldungstexte rückwärts auflösen.** Wer eine Fehlermeldung vor sich hat und ihre Herkunft sucht, findet sie in den Label-Ressourcen — nicht in den `AxLabelFile`-XMLs, sondern unter `<Paket>/<Modell>/AxLabelFile/LabelResources/<Sprache>/<Datei>.<Sprache>.label.txt` im Format `LabelId=Text`. Eine Volltextsuche über die deutschen Dateien nennt Label-ID und Modul; das Präfix der ID verrät den Bereich (`Req` = Produktprogrammplanung, `Prod` = Produktionssteuerung, `Pmf` = Prozessfertigung). Ripgrep über das ganze Paketverzeichnis läuft in einen Timeout — gezielt auf `LabelResources/de/*.txt` einschränken.

**Deutsche Menübezeichnungen nie erfinden.** Die Oberfläche ist deutsch, die Doku englisch. Statt zu übersetzen: Label-ID aus dem Index holen und per `d365fo_get_label` auflösen, oder dem Benutzer die `mi=`-URL geben.

**Enum-Werte immer vorher prüfen** mit `d365fo_get_enumeration_fields`. Ungültige Werte erzeugen keinen Fehler — das Feld bleibt still leer (so geschehen bei `LedgerJournalType`: korrekt ist `Payment`, nicht `VendPayment`).

**Fachliche Vorgehensweisen** über `microsoft-learn` belegen statt aus dem Gedächtnis.

**Einrichtung lesen, die OData nicht hergibt.** Alle WHS-Einrichtungsentitäten (`WHSWarehouseWorkTemplateEntity`, `WHSWarehouseLocationDirectiveEntity` und Verwandte) sind `data_service_enabled = 0` — nur Datenverwaltung, kein OData. Auf der Onebox liegt die Anwendungsdatenbank aber lokal und lässt sich direkt lesen:

```bash
SQLCMD="/c/Program Files/Microsoft SQL Server/Client SDK/ODBC/170/Tools/Binn/sqlcmd"
"$SQLCMD" -S localhost -d AxDB -E -W -s"|" -Q "SET NOCOUNT ON;
SELECT WORKTEMPLATECODE, WORKTRANSTYPE, WORKPOOLID, WORKTEMPLATEVALID
FROM WHSWORKTEMPLATETABLE WHERE DATAAREAID='cai1';"
```

Spalten in Großschreibung, `DATAAREAID` kleingeschrieben, Enums als Zahl (`WHSWorkTransType`: 1 Bestellungen, 2 Aufträge, 3 Rohmaterialentnahme, 4 Einlagerung Fertigerzeugnisse, 16 Kuppel-/Nebenprodukte; `WHSWorkType`: 1 Entnahme, 2 Einlagern). Tabellen- und Feld-IDs über `SQLDICTIONARY` auflösen. **Nur lesen** — der AOS hält eigene Zwischenspeicher, Schreibvorgänge an ihm vorbei sind nicht sichtbar und nicht validiert.

## Arbeit über OData

- **`dataAreaId` beim Anlegen mitgeben** (Kleinschreibung, z. B. `cai1`) — steuert den Mandantenkontext ohne UI-Wechsel.
- **Nach jedem Schreiben zurücklesen.** Schreibvorgänge melden gelegentlich Erfolg, ohne etwas zu ändern.
- **Bei stillem Fehlschlag: erneut versuchen.** Direkt nach asynchronen Vorgängen (z. B. Kontostruktur-Aktivierung) verwirft D365 Folgeschreibungen kommentarlos; derselbe Aufruf klappt kurz darauf.
- **Insert-gesperrte Felder weglassen**, sie werden vom System gefüllt: `Name` (Ledger), `InUse` (Nummernkreis), `VoucherSeriesCompanyId` (Erfassung), `LineNumber` (Journalzeile).
- **Feldnamen je Entität prüfen**, auch bei verwandten Entitäten. `TaxGroupData` nutzt `TaxGroupId`/`TaxCodeId`; das Kreditoren-Buchungsprofil `AccountGroupNumber`/`SummaryAccountDisplayValue`, das Debitoren-Pendant dagegen `AccountOrGroupNumber`/`SummaryMainAccountIdDisplayValue`.
- **Kontowerte brauchen die volle Dimensionszahl:** `AccountDisplayValue` erwartet so viele Trennzeichen, wie das globale Dimensionsformat Dimensionen führt — hier drei, also `1600---`.
- **Enum-Felder im Schlüssel brauchen das OData-Enum-Literal.** MCP-Update-Werkzeug und `do_update.py` schreiben sie als Zeichenkette (`ScopeType='DataArea'`); der AOS antwortet mit 404 „No route data". Richtig ist `ScopeType=Microsoft.Dynamics.DataEntities.NumberSequenceType'DataArea'` — den Enum-Namen aus der Entitäts-XML im Quellcode-Index holen und die URL selbst bauen (`curl -X PATCH` mit Bearer-Token aus `d365fo-mcp/.env`). Betrifft unter anderem `SequenceV2Tables` (Schlüssel `NumberSequenceCode` + `ScopeType` + `ScopeValue`).
- **Artikelanlage ist zweistufig.** Erst `ProductsV2` (globales Produkt: `ProductType`, `ProductSubType`, `ProductName`, Dimensionsgruppen), dann `ReleasedProductsV2` (Freigabe im Mandanten). Bei der Freigabe sind `ProductType` und `ProductName` insert-gesperrt, `ProductNumber` ist dagegen Pflicht als Verweis auf den globalen Stamm.
- **Die Artikelgruppe heißt im Entity `ProductGroupId`**, nicht `ItemGroupId` — und lässt sich nur per Update setzen, nicht beim Anlegen.
- **Dimensionsgruppen stehen doppelt: am globalen Produkt und am freigegebenen Artikel.** Folge der zweistufigen Anlage. Die Gruppe am Artikel lässt sich nur ändern, wenn die am Produkt leer ist oder übereinstimmt („Die Lagerdimensionsgruppe für das freigegebene Produkt muss der des Produkts entsprechen"). Also erst `ProductsV2.StorageDimensionGroupName` leeren, dann `ReleasedProductsV2` setzen — beides über OData möglich.
- **Das WMS-Migrationswerkzeug greift bei CAI1 nicht.** `ReleasedProductStorageDimensionGroupChangeRequests` verlangt, dass die *bisherige* Gruppe des Artikels die Dimension Lagerplatz aktiv hat (`InventTableStorageDimensionGroupChangeRequest.validateField`, Prüfung `WMSLocationIdFlag`). CAI1-Artikel stehen auf `SiteWH` ohne Lagerplatz — das Werkzeug ist damit unbrauchbar, der direkte Weg über `ReleasedProductsV2` ist der richtige.
- **`ItemBatches` ist nur teilweise änderbar.** `BatchExpirationDate` und `BatchDescription` lassen sich per PATCH setzen; `BestBeforeDate`, `ManufacturingDate` und `BatchDispositionCode` antworten mit „403 — update not allowed for field". Das ist keine Validierung, sondern die Entität selbst; diese Felder gehören in die Oberfläche (`mi=InventBatch`).
- **Journalzeilen lassen sich über OData nicht per Schlüssel löschen oder ändern.** `InventoryMovementJournalEntriesV4` hat einen 19-teiligen Schlüssel; die daraus gebaute URL weist IIS mit „HTTP 400 — The request URL is invalid" ab. Zeilen also gleich richtig anlegen, sonst über die Oberfläche korrigieren.
- **„Lagerbuchungen offen" beim Gruppenwechsel ist ein irreführender Text.** `InventTableInventoryDimensionGroups.checkStorageDimGroupWHSChange` prüft nur `inventTable.hasInventTrans()` — ob überhaupt je eine Lagerbuchung existiert — und verbietet dann jeden Wechsel, bei dem sich `IsWarehouseWHSEnabled` ändert. Weder Ausbuchen noch Lagerabschluss helfen; die Buchungssätze bleiben dauerhaft. Der Weg für Artikel mit Historie ist zweistufig: erst auf eine **Nicht-WMS-Gruppe mit aktiver Lagerplatzdimension** wechseln (z. B. `SiteWH` → `SiteWHLoc`, beide nicht WMS, die Prüfung greift nicht), dann über das Migrationswerkzeug `ReleasedProductStorageDimensionGroupChangeRequests` nach WMS — das verlangt genau diese aktive Lagerplatzdimension in der Quellgruppe. Nur Artikel ganz ohne Lagerbuchungen lassen sich direkt umstellen.

**Der Richtliniencode einer Lagerplatzrichtlinie ist meist eine Falle.** Er wird exakt verglichen (`locDirTable.LocDirHintCode == _locDirHintCode`, leer trifft nur leer) und stammt einzig aus der Arbeitsvorlagenzeile (`WhsWorkCreate.determineLocDirHintCodeForPickPutLocation`). Das Formular lässt ihn aber kaum eingeben: Auf jeder **Entnahmezeile** ist das Feld abgeschaltet und wird geleert; auf einer **Einlagerungszeile** eingehender Auftragstypen (Bestellungen, Fertigerzeugnisse, Kuppel-/Nebenprodukte) nur offen, wenn danach noch eine Einlagerung folgt — bei zweizeiligen Vorlagen also nie. Eine Richtlinie mit Code, die keine Vorlage bedienen kann, wird bei der Arbeitserstellung nie gefunden. Ohne konkurrierende Richtlinien je Auftragstyp und Arbeitstyp: Code weglassen. Akzeptanztests dürfen sich davon nicht täuschen lassen — sie liefern den Code aus einem eigenen Feld und werden grün, wo die Arbeitserstellung scheitert.

**Die Arbeitsrichtlinie am Ausgabelagerplatz ist ein Verzicht, kein Freischalter.** `WMSLocation.checkAllowedAsOutputLocation`: Ein Ausgabelagerplatz ist zulässig, wenn er ladungsträgergesteuert ist — *oder* wenn eine Arbeitsrichtlinie das Erzeugen der Einlagerungsarbeit überspringt. Wer an einem Platz ohne Ladungsträger das Kennzeichen Standard-Fertigwarenplatz setzen will, bekommt „Für den Lagerplatz %1 ist keine Arbeitsrichtlinie vorhanden". Die Richtlinie beseitigt die Meldung, aber dann entsteht dort auch nie Arbeit — Arbeitsvorlage und Einlagerungsrichtlinie laufen ins Leere. Soll Arbeit entstehen, gehört der Haken *Ladungsträgernachverfolgung verwenden* ans Lagerplatzprofil.

**Lagerplätze gehen über OData, Lagerplatzprofile nicht.** `WarehouseLocations` ist les- und schreibbar (Pflichtfelder beim Anlegen: `WarehouseId`, `WarehouseLocationId`, `WarehouseZoneId`, `WarehouseLocationProfileId`, `WarehouseLocationType`, `WarehouseAisleId`, `IsWarehouseLocationIdManual`); die Standardkennzeichen wie `IsDefaultProductionInputWarehouseLocation` lassen sich gleich beim Anlegen mitgeben. `WarehouseLocationProfiles` und die Lagerplatzrichtlinien antworten dagegen mit 404 — dafür `mi=WHSLocationProfile` und `mi=WHSLocDirTable`. Zonen sind mandantenweit, nicht lagerortgebunden: Dieselbe Zone lässt sich in mehreren Lagerorten verwenden, und eine Aktionsabfrage auf die Zone greift dort ebenso.

**Wellenvorlagen brauchen erst die Buchungsmethoden.** `WHSPostMethod` ist mandantenabhängig und in einem frisch angelegten Mandanten leer; das Nachschlagefeld der Wellenvorlagenzeile liest daraus (`WHSPostMethod::findByMethodName`), also lässt sich ohne Meldung keine Methode zuordnen. Erst `mi=WHSPostMethod` → **Methoden erneut generieren**. Die deutschen Bezeichnungen sind lückenhaft: `createLoads`, `prodPickQty`, `prodAllocateWave` und `prodCreateWork` erscheinen unübersetzt, während `buildLoads` „Ladungen erstellen" heißt — wer nach der deutschen Bezeichnung greift, erwischt die falsche Methode.

**Ohne Benutzerlagerplatz bewegt sich in einem WMS-Lagerort nichts.** Jede Bestandszeile mit Lagerplatz scheitert sonst an „Das Benutzerlagerplatzprofil ist nicht in den Parametern eingerichtet" (`@WAX1646`, geworfen in `WMSLocation.whsLocationIsUserLocation`). Das Feld heißt `WHSParameters.UserLocType`, ist aber ein **Lagerplatzprofil**: Sein EDT `WHSUserLocType` erbt von `WHSLocProfileId`, und verglichen wird gegen `LocProfileId`. Das Profil muss ladungsträgernachverfolgt sein und Artikel, Chargen und Bestandsstatus mischen dürfen; einzelne Plätze legt das System je Mitarbeiter selbst an.

**Anfangsbestände über OData: Reihenfolge beachten.** Erst Chargen (`ItemBatches`, POST geht — anders als PATCH), dann Ladungsträger (`LicensePlates`, sonst „Ladungsträger %1 ist nicht vorhanden"), dann der Journalkopf (`InventoryMovementJournalHeaders` — `JournalNumber` ist Pflicht und kommt aus der Aktion `GetInventJournalHeaderNumberSeq` auf `InventInventoryDataServiceNumberSequenceEntities`), zuletzt die Zeilen (`InventoryMovementJournalEntriesV4`). Gebucht wird in der Oberfläche; eine Buchungsaktion gibt es auch für Bestandsjournale nicht.

**Bewegungsjournalzeilen brauchen ein Gegenkonto an der Zeile — das Lagerbuchungsprofil hilft nicht.** `InventMov_Jour_Movement` überschreibt `accountOperations()` und gibt schlicht `inventJournalTrans.LedgerDimension` zurück; der Eintrag „Bestandsaufwendungen, Gewinn" im Lagerbuchungsprofil wird nie gelesen. Fehlt das Gegenkonto, meldet die Prüfung beides zugleich: „Gegenkonto wurde nicht angegeben" (`@SYS25236`) und „Einstellung für Sachkonto für 'Bestandsaufwendungen, Gewinn' nicht angegeben" (`@SYS25235`) — zwei Meldungen, eine Ursache. Über OData ist das Feld `OffsetMainAccountIdDisplayValue`, und es nimmt die **nackte Kontonummer** (`"4830"`), keine Dimensionstrennzeichen. Dauerhaft löst man es mit einem Standard-Gegenkonto am Journalnamen (`mi=InventJournalName`).

**Ein missratenes Journal wirft man über den Kopf weg.** Zeilen lassen sich wegen des 19-teiligen Schlüssels weder ändern noch löschen, `DELETE` auf `InventoryMovementJournalHeaders(dataAreaId='cai1',JournalNumber='…')` antwortet dagegen mit 204 und nimmt die Zeilen mit. Die Journalnummer aus `GetInventJournalHeaderNumberSeq` lässt sich danach für den neuen Kopf wiederverwenden.

## Nur über die Oberfläche möglich

Nicht versuchen, das per Schnittstelle zu lösen — diese Vorgänge sind in 10.0.48 nicht exponiert:

- Nummernkreis-Assistent (Generierung für einen neuen Mandanten)
- Buchen von Journalen (`IsPosted` ist schreibgeschützt, keine Buchungsaktion)
- Lagerbuchungsprofile (existieren gar nicht als Entität)
- Artikelgruppen (nur lesend)
- Produktionssteuerungsgruppen (nur DMF-Import)
- Produktprogrammpläne und Planungsparameter (`ReqMasterPlanEntity`, `ReqMasterPlanningParametersEntity` sind `data_service_enabled = 0`), ebenso das Starten eines Planungslaufs und das Umwandeln von Bestellvorschlägen — `PlannedOrders` ist nur lesbar. Gruppen, Artikeldeckung, Standardauftragseinstellungen und Planzahlen gehen dagegen über OData.
- Zuordnung Kontostruktur ↔ Ledger bei frisch aktivierter Struktur (siehe Retry-Hinweis oben)

Wenn ein Schritt die UI braucht: dem Benutzer die `mi=`-URL nennen, nicht den geratenen Menüpfad.

## Konventionen im Mandanten CAI1

- **Sprache:** Bezeichnungen deutsch, Schlüssel kurz und sprechend (`ROH`, `FERT`, `VSt19`, `AR-EU`).
- **Kontenrahmen SKR04**, Klassensystematik einhalten. Konten, die der SKR04 nicht kennt, aber D365 braucht, sind in `docs/mandant-cai1.html` als Ergänzungen dokumentiert — neue Ergänzungen dort nachtragen.
- **Nummernkreise:** mandantenspezifisch mit Präfix `CAI1_`, Belegformate sprechend (`SKB-######`).
- **Steuerkonten** brauchen `PostingType = Tax`, bevor sie einer Buchungsgruppe zugewiesen werden können.

Ankerkonten: Forderungen `1400`, Verbindlichkeiten `3300`, Kasse `1600`, Bank `1800`, Vorsteuer `1406`, Umsatzsteuer `3806`, Unfertige `1100`, Fertige `1200`, Rohstoffe `1000`.

## Ausbau: Prozessfertigung Klebstoffe

Zuerst nötig, weil blockierend für jede Bestands- und Produktionsbuchung:

1. Lagerbuchungsprofile (UI)
2. Artikelgruppen (UI)
3. Produktionssteuerungsgruppen (UI/DMF)

Danach die fachlichen Bausteine der Klebstoffproduktion:

- **Formeln statt Stücklisten**, Formelversionen, Rezepturskalierung, Mindest-/Maximalchargengröße
- **Chargenverwaltung** durchgängig, mit Chargenattributen (Viskosität, Festkörpergehalt, Dichte, pH)
- **Haltbarkeit** — MHD/Verfallsdatum, Chargendisposition, Sperrlogik
- **Einheiten und Dichte** — Produktion in kg, Verkauf oft in Litern oder Gebinden; Umrechnung sauber aufsetzen
- **Kuppel- und Nebenprodukte**, Ausschuss/Verschnitt
- **Ressourcen** — Reaktoren und Mischer mit Kapazität; Reinigungs- und Rüstzeiten zwischen Chargen sind bei Klebstoffen relevant
- **Qualitätsmanagement** — Prüfaufträge bei der Chargenfreigabe
- **Gefahrstoff und Compliance** — GHS-Einstufung, Sicherheitsdatenblätter, ADR bei lösemittelhaltigen Produkten, REACH

Getroffene Festlegungen:

- **Sachkontenbuchung = Produktionsgruppen** (Produktionssteuerungsparameter). Alle Produktionskonten stehen im Produktionsbuchungsprofil `PROD`, nicht in den Lagerbuchungsprofilen. Jeder freigegebene Artikel braucht die Zuordnung zu `PROD`.
- **Bewertungsmethode = gleitender Durchschnitt** (in D365 deutsch: „flexibler Durchschnitt"). Folge: keine Standardkostenabweichungen, die Konten `5920`–`5940` bleiben ungenutzt; Differenzen laufen über `5910`.
- **Chargenpflicht für alle Artikel.** Roh-, Halb- und Fertigwaren tragen `Batch-Phy`. Durchgängige Rückverfolgung vom Lieferantenlos bis zur Kundencharge. Die Nachverfolgungsdimensionsgruppe ist nur beim Anlegen des Produkts setzbar — bei jedem neuen Artikel gleich mitgeben.
- **2K-Systeme als getrennte Artikel plus Set.** Harz und Härter je ein eigener Artikel mit eigener Formel, Charge und GHS-Einstufung; der Verkauf läuft über einen dritten Artikel mit Stückliste.
- **Haltbarkeit und Chargendisposition beide aktiv.** Je Artikel Haltbarkeitsvorschau, Haltbarkeitsdauer und Mindesthaltbarkeit in Tagen ab Herstelldatum; dazu Dispositionscodes für frei und gesperrt, damit abgelaufene oder nicht freigegebene Chargen von Reservierung, Kommissionierung und Planung ausgeschlossen werden. Grundlage für die spätere Chargenfreigabe per Prüfauftrag.
- **Gefahrstoff-Stammdaten im System, Dokumente extern.** Regelwerk, Klasse, Division, UN-Nummer, Verpackungsgruppe und Versandbezeichnung am Artikel. Sicherheitsdatenblätter und ADR-Papiere bleiben außerhalb — die Gefahrgut-Versanddokumente von D365 hängen an Sendungen und Ladungen und bräuchten WMS und Transportmanagement, die CAI1 bewusst nicht nutzt.

## Offene Kleinigkeiten am Mandanten

- Erfassung `SKB`: „Beträge inkl. Steuer" steht auf Ja, für Sachkontenerfassung meist unerwünscht
- Firmenanschrift ist Platzhalter (Industriestraße 1, 80333 München), USt-IdNr. fehlt
- Steuergruppe `AP-DRITT` bewusst ohne Steuercode — Einfuhrumsatzsteuer nicht modelliert
