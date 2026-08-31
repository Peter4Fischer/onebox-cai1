$ErrorActionPreference = 'Stop'

$AOSDirectory    = 'C:\AOSService\PackagesLocalDirectory'
$AOSBinDirectory = Join-Path $AOSDirectory 'Bin'

# Basisabhaengigkeit fuer die Instrumentation-Assemblies
[void][Reflection.Assembly]::LoadFrom("$AOSBinDirectory\Microsoft.Diagnostics.Tracing.EventSource.dll")

# Katalog-Definitionen: Anzeigename, relativer Quellpfad, Setup-Typ
$catalogs = @(
    @{ Name = 'Subledger';            Rel = 'Subledger\bin\Microsoft.Dynamics.Subledger.Instrumentation.dll';                     Type = 'Microsoft.Dynamics.Subledger.Instrumentation.PerformanceCounterCatalog' }
    @{ Name = 'Tax';                  Rel = 'Tax\bin\Microsoft.Dynamics.Tax.Instrumentation.dll';                               Type = 'Microsoft.Dynamics.Tax.Instrumentation.PerformanceCounterCatalog' }
    @{ Name = 'SourceDocumentation';  Rel = 'SourceDocumentation\bin\Microsoft.Dynamics.SourceDocumentation.Instrumentation.dll'; Type = 'Microsoft.Dynamics.SourceDocumentation.Instrumentation.PerformanceCounterCatalog' }
    @{ Name = 'ProductConfiguration'; Rel = 'ProductConfiguration\bin\Microsoft.Dynamics.ProductConfiguration.Instrumentation.dll'; Type = 'Microsoft.Dynamics.ProductConfiguration.Instrumentation.PerformanceCounterCatalog' }
)

foreach ($c in $catalogs) {
    $source = Join-Path $AOSDirectory $c.Rel
    $dllName = Split-Path $source -Leaf
    $dest = Join-Path $AOSBinDirectory $dllName

    if (-not (Test-Path $source)) {
        Write-Host ("[SKIP] {0}: Quelle nicht vorhanden ({1})" -f $c.Name, $source) -ForegroundColor Yellow
        continue
    }

    try {
        # DLL nach Bin kopieren; ist sie dort bereits vom AOS geladen (gesperrt),
        # verwenden wir die vorhandene Bin-Kopie und ueberspringen das Kopieren.
        try {
            Copy-Item -Path $source -Destination $AOSBinDirectory -Force
        }
        catch [System.IO.IOException] {
            if (Test-Path $dest) {
                Write-Host ("[INFO] {0}: Bin-DLL gesperrt (vom AOS geladen) - verwende vorhandene Kopie" -f $c.Name) -ForegroundColor DarkGray
            } else {
                throw
            }
        }
        $asm = [Reflection.Assembly]::LoadFrom($dest)
        $type = $asm.GetType($c.Type)
        if ($null -eq $type) {
            Write-Host ("[SKIP] {0}: Typ {1} nicht gefunden" -f $c.Name, $c.Type) -ForegroundColor Yellow
            continue
        }
        $type.GetMethod('Setup').Invoke($null, $null) | Out-Null
        Write-Host ("[OK]   {0}: PerformanceCounterCatalog.Setup() erfolgreich" -f $c.Name) -ForegroundColor Green
    }
    catch {
        Write-Host ("[FEHLER] {0}: {1}" -f $c.Name, $_.Exception.Message) -ForegroundColor Red
    }
}
