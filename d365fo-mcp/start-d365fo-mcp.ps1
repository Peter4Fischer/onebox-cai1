# Startet den d365fo-fastmcp-server fuer Claude Code (stdio-Transport).
# Laedt die Credentials aus .env in Prozess-Umgebungsvariablen, damit das
# Secret nur in der (ACL-gehaerteten) .env liegt und nicht in der MCP-Config.
$ErrorActionPreference = 'Stop'
$dir = $PSScriptRoot

# .env -> Prozess-Env
Get-Content (Join-Path $dir '.env') | ForEach-Object {
    if ($_ -match '^\s*([^#][^=]*?)\s*=\s*(.*?)\s*$') {
        [Environment]::SetEnvironmentVariable($matches[1], $matches[2])
    }
}

# UTF-8, damit die Emoji-Ausgaben des Servers nicht crashen
$env:PYTHONUTF8 = '1'
$env:PYTHONIOENCODING = 'utf-8'

# Server im Vordergrund starten; stdin/stdout gehen an Claude Code (MCP stdio)
& (Join-Path $dir '.venv\Scripts\d365fo-fastmcp-server.exe') --transport stdio
