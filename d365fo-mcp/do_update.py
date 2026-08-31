"""Direktes Update/Delete ueber die d365fo_client-Bibliothek (umgeht den MCP-Tool-Bug).

Aufruf:
  python do_update.py update <EntitySet> <KeyJSON> <DataJSON>
  python do_update.py delete <EntitySet> <KeyJSON>
Beispiel:
  python do_update.py update Ledgers "{\"LegalEntityId\":\"<MANDANT>\"}" "{\"AccountStructureName1\":\"<MANDANT>\"}"
"""
import asyncio, json, os, sys

with open(os.path.join(os.path.dirname(__file__), '.env')) as f:
    for line in f:
        line = line.strip()
        if line and not line.startswith('#') and '=' in line:
            k, v = line.split('=', 1)
            os.environ[k.strip()] = v.strip()
os.environ['PYTHONUTF8'] = '1'

from d365fo_client.mcp.client_manager import D365FOClientManager
from d365fo_client.profile_manager import ProfileManager

async def main():
    mode, entity = sys.argv[1], sys.argv[2]
    key = json.loads(sys.argv[3])
    pm = ProfileManager(config_path=r"C:\Users\localadmin\AppData\Local\d365fo-client\config.yaml")
    mgr = D365FOClientManager(profile_manager=pm)
    client = await mgr.get_client('default')
    if mode == 'update':
        data = json.loads(sys.argv[4])
        result = await client.update_entity(entity, key, data)
        print(json.dumps({'updated': True, 'data': result}, ensure_ascii=False, default=str)[:2000])
    elif mode == 'delete':
        await client.delete_entity(entity, key)
        print(json.dumps({'deleted': True}))

asyncio.run(main())
