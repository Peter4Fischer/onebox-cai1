# Setzt das D365FO_CLIENT_SECRET sicher in die .env, ohne Klartext im Chat/Terminal-Echo.
# AUSFUEHREN (nicht Zeilen einzeln einfuegen!):
#     & 'C:\Users\localadmin\Desktop\VibeConfig\Onebox-Backup-Template\d365fo-mcp\set-secret.ps1'
# Dann bei der Abfrage NUR den Secret-Wert einfuegen und einmal Enter.

$envPath = Join-Path $PSScriptRoot '.env'

$sec = Read-Host 'Neues Client-Secret (Eingabe ist unsichtbar)' -AsSecureString
$bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($sec)
try {
    $plain = [Runtime.InteropServices.Marshal]::PtrToStringAuto($bstr)
} finally {
    [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr)
}
$plain = $plain.Trim()

if ([string]::IsNullOrWhiteSpace($plain)) {
    Write-Host 'ABBRUCH: Es wurde kein Wert eingegeben.' -ForegroundColor Red
    return
}

# Zeile ersetzen (oder anhaengen, falls nicht vorhanden), ASCII ohne BOM
$content = Get-Content $envPath
if ($content -match '^D365FO_CLIENT_SECRET=') {
    $content = $content -replace '^D365FO_CLIENT_SECRET=.*', ("D365FO_CLIENT_SECRET=" + $plain)
} else {
    $content += ("D365FO_CLIENT_SECRET=" + $plain)
}
Set-Content -Path $envPath -Value $content -Encoding ascii

$len = $plain.Length
Remove-Variable plain, sec, content -ErrorAction SilentlyContinue

Write-Host ("OK: Secret geschrieben (Laenge: {0} Zeichen)." -f $len) -ForegroundColor Green
Write-Host 'Naechster Schritt: Claude Bescheid geben -> Verbindungstest.' -ForegroundColor Cyan
