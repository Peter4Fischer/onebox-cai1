# Pollt das Device-Code-Token und testet danach die WMA-Endpunkte mit dem User-Token.
import os, re, sys, time, json, requests, urllib3
urllib3.disable_warnings()
sys.stdout.reconfigure(encoding='utf-8')

base = os.environ.get('D365FO_BASE_URL') or os.environ.get('D365FO_URL')
tenant = os.environ.get('D365FO_TENANT_ID')
cid = os.environ.get('D365FO_CLIENT_ID')
device_code = sys.argv[1]

tok = None
deadline = time.time() + 880
while time.time() < deadline:
    r = requests.post(f'https://login.microsoftonline.com/{tenant}/oauth2/token', data={
        'grant_type': 'urn:ietf:params:oauth:grant-type:device_code',
        'client_id': cid, 'code': device_code, 'resource': base}, timeout=30)
    d = r.json()
    if 'access_token' in d:
        tok = d['access_token']
        break
    err = d.get('error')
    if err == 'authorization_pending':
        time.sleep(6)
        continue
    print('ABBRUCH:', err, '-', d.get('error_description', '')[:300])
    sys.exit(1)

if not tok:
    print('TIMEOUT: kein Token nach 15 Minuten')
    sys.exit(1)

print('USER-TOKEN ERHALTEN!')
H = {'Authorization': f'Bearer {tok}', 'Content-Type': 'application/json'}

r = requests.post(f'{base}/api/services/WHSMobileAppServices/WHSMobileAppService/getCompanies',
                  headers=H, json={}, verify=False, timeout=60)
print('getCompanies ->', r.status_code, r.text[:150])

# getUserSettings: fehlende Pflichtparameter iterativ ergänzen
body = {'_userId': 'WHZL', '_company': '<MANDANT>'}
for _ in range(10):
    r = requests.post(f'{base}/api/services/WHSMobileAppServices/WHSMobileAppService/getUserSettings',
                      headers=H, json=body, verify=False, timeout=60)
    print('getUserSettings ->', r.status_code, r.text[:250])
    m = re.search(r"Parameter '(\w+)' is not found", r.text)
    if r.status_code != 400 or not m:
        break
    body[m.group(1)] = 'test'

# isFeatureEnabled
r = requests.post(f'{base}/api/services/WHSMobileAppServices/WHSMobileAppService/areFeaturesEnabled',
                  headers=H, json={'_featureNames': ['WarehouseManagementMobileAppV4']}, verify=False, timeout=60)
print('areFeaturesEnabled ->', r.status_code, r.text[:200])
