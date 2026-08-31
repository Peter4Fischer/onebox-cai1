# Baut einen SQLite-Index ueber den X++-Quellcode-Baum der Onebox.
# Struktur: PackagesLocalDirectory\<Model>\<Package>\Ax<Typ>\<Element>.xml
# Ergebnis: d365-source-index/index.sqlite, Tabelle elements(type, name, model, package, path)
import os
import sqlite3
import sys
import time

ROOT = r"C:\AosService\PackagesLocalDirectory"
OUT_DIR = os.path.dirname(os.path.abspath(__file__))
DB_PATH = os.path.join(OUT_DIR, "index.sqlite")

def main():
    t0 = time.time()
    if os.path.exists(DB_PATH):
        os.remove(DB_PATH)
    con = sqlite3.connect(DB_PATH)
    cur = con.cursor()
    cur.execute("CREATE TABLE elements (type TEXT, name TEXT, model TEXT, package TEXT, path TEXT)")
    cur.execute("CREATE TABLE meta (key TEXT, value TEXT)")

    rows = []
    skipped = 0
    for model in os.listdir(ROOT):
        model_dir = os.path.join(ROOT, model)
        if not os.path.isdir(model_dir):
            continue
        for package in os.listdir(model_dir):
            pkg_dir = os.path.join(model_dir, package)
            if not os.path.isdir(pkg_dir):
                continue
            for entry in os.listdir(pkg_dir):
                type_dir = os.path.join(pkg_dir, entry)
                # Nur Element-Ordner (AxClass, AxTable, ...) aufnehmen
                if not entry.startswith("Ax") or not os.path.isdir(type_dir):
                    continue
                for dirpath, _dirs, files in os.walk(type_dir):
                    for f in files:
                        if f.lower().endswith(".xml"):
                            rows.append((entry, f[:-4], model, package,
                                         os.path.join(dirpath, f)))
                        else:
                            skipped += 1
                if len(rows) >= 50000:
                    cur.executemany("INSERT INTO elements VALUES (?,?,?,?,?)", rows)
                    rows.clear()
    if rows:
        cur.executemany("INSERT INTO elements VALUES (?,?,?,?,?)", rows)

    cur.execute("CREATE INDEX idx_elements_name ON elements(type, name)")
    cur.execute("CREATE INDEX idx_elements_path ON elements(path)")
    cur.execute("INSERT INTO meta VALUES ('built_at', datetime('now', 'localtime'))")
    cur.execute("INSERT INTO meta VALUES ('source_root', ?)", (ROOT,))
    cur.execute("SELECT COUNT(*) FROM elements")
    total = cur.fetchone()[0]
    cur.execute("INSERT INTO meta VALUES ('element_count', ?)", (str(total),))
    con.commit()
    con.close()
    print(f"Fertig: {total} Elemente indiziert ({skipped} Nicht-XML uebersprungen) in {time.time()-t0:.0f}s")
    print(f"DB: {DB_PATH}")

if __name__ == "__main__":
    sys.exit(main())
