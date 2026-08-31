$dir = $PSScriptRoot
Get-Content (Join-Path $dir '.env') | ForEach-Object {
    if ($_ -match '^\s*([^#][^=]*?)\s*=\s*(.*?)\s*$') {
        Set-Item -Path ('env:' + $matches[1]) -Value $matches[2]
    }
}
$tenant = $env:D365FO_TENANT_ID; $cid = $env:D365FO_CLIENT_ID; $sec = $env:D365FO_CLIENT_SECRET
if (-not $tenant) { $tenant = $env:AZURE_TENANT_ID; $cid = $env:AZURE_CLIENT_ID; $sec = $env:AZURE_CLIENT_SECRET }
$body = @{ client_id = $cid; client_secret = $sec; scope = 'https://usnconeboxax1aos.cloud.onebox.dynamics.com/.default'; grant_type = 'client_credentials' }
$tok = (Invoke-RestMethod -Method Post -Uri "https://login.microsoftonline.com/$tenant/oauth2/v2.0/token" -Body $body).access_token
$h = @{ Authorization = "Bearer $tok" }
$urls = @(
    'https://usnconeboxax1aos.cloud.onebox.dynamics.com/api/services/WHSMobileApp/WHSMobileAppService/GetWarehouses',
    'https://usnconeboxax1aos.cloud.onebox.dynamics.com/api/services/WHSMobileApp/WHSMobileAppService/GetCompanies'
)
foreach ($u in $urls) {
    try {
        $r = Invoke-RestMethod -Uri $u -Headers $h -Method Post -ContentType 'application/json' -Body '{}'
        $json = $r | ConvertTo-Json -Depth 3 -Compress
        Write-Host "$u => OK: $($json.Substring(0, [Math]::Min(400, $json.Length)))"
    }
    catch {
        Write-Host "$u => ERROR $($_.Exception.Response.StatusCode.value__) $($_.ErrorDetails.Message)"
    }
}
