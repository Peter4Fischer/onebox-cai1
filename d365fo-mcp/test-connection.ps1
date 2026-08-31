# Verbindungstest ohne Claude Code (siehe README.md)
$env:PYTHONUTF8 = '1'
$dir = $PSScriptRoot
Get-Content (Join-Path $dir '.env') | ForEach-Object {
    if ($_ -match '^\s*([^#][^=]*?)\s*=\s*(.*?)\s*$') {
        [Environment]::SetEnvironmentVariable($matches[1], $matches[2])
    }
}
& (Join-Path $dir '.venv\Scripts\d365fo-client.exe') --auth-mode explicit test
