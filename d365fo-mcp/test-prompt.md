# Test-Prompt für die D365-MCP-Integration
Nach dem Neustart von Claude Code (im Ordner C:\Users\localadmin\Desktop\VibeConfig\Onebox-Backup-Template) und
Bestätigung des MCP-Servers `d365fo` diesen Prompt einfügen:

---

Teste unsere D365-MCP-Integration (`d365fo`) Schritt für Schritt und zeig mir nach jedem
Schritt kurz das Ergebnis. Führe noch KEINE Buchung/Änderung aus, bis ich ausdrücklich zustimme:

1. **Verbindung/Version:** Ruf die D365-Umgebungsversion ab (erwartet: 10.0.48).
2. **OData-Read:** Lies die ersten 3 `LegalEntities` und zeig Name + Kürzel.
3. **Actions suchen:** Nutze `d365fo_search_actions`, um Actions rund um Bestellungen zu
   finden (Suchbegriffe u. a. „purch", „confirm", „PurchaseOrder"). Liste die Treffer mit
   Entity/Action-Namen.
4. **Bestellung lesen:** Finde die passende PO-Entity (z. B. `PurchaseOrderHeadersV2`) und
   lies die neueste Bestellung (top 1) — zeig PO-Nummer, Lieferant und Status.
5. **Buchungs-Bewertung:** Fass zusammen, ob wir eine **PO-Bestätigung** über eine
   vorhandene Standard-OData-Action buchen können. Falls nein, empfiehl den Weg über eine
   `ICustomAPI`-/JSON-Service-Klasse und skizziere, was dafür in X++ nötig wäre.

Stopp danach und warte auf mein OK, bevor du irgendetwas buchst.

---

## Optionaler Folgeschritt (erst nach deinem OK)
Wenn Schritt 5 eine gangbare Buchungs-Action ergibt: „Lege eine Test-Bestellung an (oder nutze
eine bestehende Entwurfs-PO) und buche die Bestätigung. Zeig mir vorher die genauen
Parameter, die du senden willst."

