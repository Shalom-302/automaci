import sys, json, re, time, uuid, urllib.request, urllib.error
sys.path.insert(0, 'D:/agentsys')
import agentsys as A
A.say = lambda *a, **k: None
child = A.child_dir('automaci'); meta = A.child_meta(child)
res = []
def ok(name, cond, extra=''):
    res.append(bool(cond)); print(('OK   ' if cond else 'ECHEC'), name, '' if cond else str(extra)[:300], flush=True)
with A.Stack(child, meta, auto_create=False) as st:
    st.compose('up', '-d', '--build', capture=True, timeout=3600)
    assert st.wait_healthy(), st.logs(60)
    base = f'http://127.0.0.1:{st.port}/api/v1'
    def call(method, path, token=None, body=None, files=None, raw=False):
        headers = {}
        data = None
        if files is not None:
            b = uuid.uuid4().hex; parts = []
            for k, v in (body or {}).items():
                parts.append(f'--{b}\r\nContent-Disposition: form-data; name="{k}"\r\n\r\n{v}\r\n'.encode())
            for k, (fn, ct, content) in files.items():
                parts.append(f'--{b}\r\nContent-Disposition: form-data; name="{k}"; filename="{fn}"\r\nContent-Type: {ct}\r\n\r\n'.encode() + content + b'\r\n')
            data = b''.join(parts) + f'--{b}--\r\n'.encode(); headers['Content-Type'] = f'multipart/form-data; boundary={b}'
        elif body is not None:
            data = json.dumps(body).encode(); headers['Content-Type'] = 'application/json'
        if token: headers['Authorization'] = f'Bearer {token}'
        req = urllib.request.Request(base + path, data=data, method=method, headers=headers)
        try:
            with urllib.request.urlopen(req, timeout=30) as r: status, content = r.status, r.read()
        except urllib.error.HTTPError as e: status, content = e.code, e.read()
        if raw: return status, content
        try: j = json.loads(content)
        except Exception: return status, {'_raw': content[:200]}
        code = j.get('code', status) if isinstance(j, dict) else status
        return code, (j.get('data') if isinstance(j, dict) and 'data' in j else j) if code == 200 else j
    def login(phone):
        c, d = call('POST', '/auth/whatsapp/request-otp', body={'phone': phone})
        if c != 200: print('request-otp', c, d); return None
        code = None
        for _ in range(10):
            time.sleep(1)
            m = re.findall(r'not sent: .*?(\d{6})', st.logs(80))
            if m: code = m[-1]; break
        c, d = call('POST', '/auth/whatsapp/verify-otp', body={'phone': phone, 'code': code})
        if c != 200: print('verify-otp', c, d); return None
        return d.get('access_token') or d.get('token')
    PDF = b'%PDF-1.4\n1 0 obj<</Type/Catalog/Pages 2 0 R>>endobj\n2 0 obj<</Type/Pages/Kids[]/Count 0>>endobj\ntrailer<</Root 1 0 R>>\n%%EOF\n'
    PNG = bytes.fromhex('89504e470d0a1a0a0000000d4948445200000001000000010802000000907753de0000000c4944415408d763f8cfc000000301010018dd8db00000000049454e44ae426082')

    # --- public
    c, d = call('GET', '/vehicles'); ok('catalogue public : 6 publiés', c == 200 and d.get('total') == 6, d)
    items = d.get('items', []) if c == 200 else []
    ok('mis en avant en tête (RAV4)', items and items[0]['model'] == 'RAV4', items[:1])
    by = {(v['brand'], v['model'], v['year']): v for v in items}
    rav4 = by.get(('Toyota', 'RAV4', 2019), {}); corolla = by.get(('Toyota', 'Corolla', 2016), {}); sportage = by.get(('Kia', 'Sportage', 2018), {}); swift = by.get(('Suzuki', 'Swift', 2017), {}); merc = by.get(('Mercedes', 'C200', 2015), {})
    c, d = call('GET', '/vehicles?inspected_only=true'); ok('filtre inspectés : 2', c == 200 and d.get('total') == 2, d)
    c, d = call('GET', '/vehicles?brand=Toyota&price_max=7000000'); ok('filtre marque+prix : 1', c == 200 and d.get('total') == 1, d)
    c, d = call('GET', '/vehicles/brands'); ok('marques', c == 200 and any(b['brand'] == 'Toyota' for b in d), d)
    c, d = call('GET', '/vehicles/cote?brand=Toyota&model=Corolla&year=2016'); ok('cote Corolla 2016', c == 200 and d.get('count') == 3 and d.get('median') == 6900000, d)
    c, d = call('GET', '/vehicles/cote?brand=Suzuki&model=Swift&year=2017'); ok('cote insuffisante -> null', c == 200 and d.get('median') is None, d)
    c, d = call('GET', f"/vehicles/{rav4.get('id')}"); ok('fiche RAV4 : inspection 92 publique', c == 200 and (d.get('inspection') or {}).get('score') == 92 and d.get('inspection_score') == 92, d)
    c, d = call('GET', '/inspections/grid-template'); ok('grille 8 x 15', c == 200 and len(d) == 8 and all(len(s['points']) == 15 for s in d), d)
    tpl = d if c == 200 else []
    c, d = call('GET', '/collaborator/vehicles'); ok('anonyme refusé (401)', c == 401, (c, d))
    c, d = call('GET', '/vehicles/7'); ok('véhicule non publié invisible (404)', c == 404, (c, d))

    # --- comptes
    awa = login('2250700000002'); parc = login('2250700000003'); adm = login('2250700000001'); g1 = login('2250700000005'); g2 = login('2250700000006')
    ok('connexions (5 comptes)', all([awa, parc, adm, g1, g2]))
    c, d = call('GET', '/auth/me', awa); ok('auth/me rôles', c == 200 and 'roles' in d, d)
    c, d = call('GET', '/backoffice/dashboard', awa); ok('acheteuse refusée au back-office (401/403)', c in (401, 403), (c, d))
    c, d = call('GET', '/collaborator/dashboard', awa); ok('acheteuse refusée espace collaborateur (401/403)', c in (401, 403), (c, d))
    c, d = call('GET', '/garage/missions', parc); ok('collaborateur refusé espace garage (401/403)', c in (401, 403), (c, d))

    # --- acheteuse
    c, d = call('GET', '/test-drives/mine', awa); ok('essais d\'Awa', c == 200 and len(d) >= 1, d)
    c, d = call('GET', '/inspections/mine', awa); ok('inspections d\'Awa (2)', c == 200 and len(d) == 2, d)
    encours = next((i for i in (d if c == 200 else []) if i['status'] == 'en_cours'), {})
    c, d = call('GET', f"/inspections/{encours.get('id')}", awa); ok('inspection en cours : frise, grille masquée', c == 200 and len(d.get('timeline', [])) == 6 and d.get('grid') is None, d)
    c, d = call('GET', '/sales/mine', awa); ok('ventes d\'Awa', c == 200 and len(d) == 1, d)
    c, d = call('GET', '/alerts', awa); ok('alertes', c == 200 and len(d) == 1, d)
    c, d = call('GET', '/vehicles/favorites', awa); ok('favoris (2)', c == 200 and len(d) == 2, d)
    c, d = call('PUT', f"/vehicles/{corolla.get('id')}/favorite", awa, {'favorite': True}); ok('ajout favori', c == 200 and d.get('is_favorite') is True, d)
    c, d = call('POST', '/sales', awa, {'vehicle_id': sportage.get('id'), 'agreed_price': 11000000, 'payment_method': 'virement', 'buyer_full_name': 'Awa Koné', 'buyer_id_number': 'CI001'}); ok('vente > 5 M sans séquestre refusée', c != 200, d)
    c, d = call('POST', '/sales', awa, {'vehicle_id': sportage.get('id'), 'agreed_price': 11000000, 'payment_method': 'sequestre', 'buyer_full_name': 'Awa Koné', 'buyer_id_number': 'CI001'}); ok('vente avec séquestre ouverte, commission 275 000', c == 200 and d.get('commission_amount') == 275000, d)
    sale = d if c == 200 else {}
    c, d = call('POST', '/sales', awa, {'vehicle_id': sportage.get('id'), 'agreed_price': 11000000, 'payment_method': 'sequestre', 'buyer_full_name': 'A', 'buyer_id_number': 'C'}); ok('2e vente ouverte sur le même véhicule refusée', c != 200, d)
    c, d = call('POST', '/test-drives', awa, {'vehicle_id': merc.get('id'), 'kind': 'video_whatsapp', 'scheduled_at': '2027-03-01T10:00:00Z'}); ok('demande d\'essai', c == 200 and d.get('status') == 'demande', d)
    td = d if c == 200 else {}
    c, d = call('POST', '/test-drives', awa, {'vehicle_id': merc.get('id'), 'kind': 'essai', 'scheduled_at': '2027-03-02T10:00:00Z'}); ok('2e essai actif refusé', c != 200, d)
    c, d = call('POST', '/inspections', awa, {'vehicle_id': corolla.get('id')}); ok('commande inspection (35 000)', c == 200 and d.get('status') == 'commandee' and d.get('price') == 35000, d)
    insp = d if c == 200 else {}

    # --- collaborateur
    c, d = call('GET', '/collaborator/dashboard', parc); ok('tableau collaborateur', c == 200 and 'vehicles_by_status' in d, d)
    c, d = call('GET', '/collaborator/vehicles', parc); ok('ses 10 véhicules', c == 200 and len(d.get('items', []) if isinstance(d, dict) else d) == 10, d)
    c, d = call('PUT', f"/collaborator/test-drives/{td.get('id')}/status", parc, {'status': 'effectue'}); ok('saut demande->effectué refusé', c != 200, d)
    c, d = call('PUT', f"/collaborator/test-drives/{td.get('id')}/status", parc, {'status': 'confirme'}); ok('essai confirmé', c == 200 and d.get('status') == 'confirme', d)
    c, d = call('POST', '/collaborator/vehicles', parc, {'brand': 'Nissan', 'model': 'Qashqai', 'year': 2018, 'fuel': 'essence', 'transmission': 'automatique', 'mileage_km': 70000, 'price': 9000000, 'commune': 'Cocody', 'origin': 'importe'}); ok('création véhicule brouillon', c == 200 and d.get('status') == 'brouillon', d)
    nv = d if c == 200 else {}
    c, d = call('POST', f"/collaborator/vehicles/{nv.get('id')}/photos", parc, files={'file': ('a.png', 'image/png', PNG)}); ok('envoi photo', c == 200 and len(d.get('photos', [])) == 1, d)
    key = (d.get('photos') or [''])[0] if c == 200 else ''
    s, content = call('GET', f'/media/{key}', raw=True); ok('photo servie par /media', s == 200 and content[:4] == PNG[:4], (s, key))
    c, d = call('POST', f"/collaborator/vehicles/{nv.get('id')}/documents", parc, body={'kind': 'carte_grise', 'latitude': '5.35', 'longitude': '-4.0'}, files={'file': ('cg.pdf', 'application/pdf', PDF)}); ok('pièce archivée avec SHA-256', c == 200 and len(d.get('sha256', '')) == 64, d)
    c, d = call('GET', f"/collaborator/vehicles/{nv.get('id')}/documents", parc); ok('pièces manquantes (dont douane car importé)', c == 200 and 'douane' in d.get('missing', []) and 'carte_grise' not in d.get('missing', []), d)
    c, d = call('POST', f"/collaborator/vehicles/{nv.get('id')}/submit", parc); ok('soumission incomplète refusée', c != 200, d)
    c, d = call('PUT', f"/collaborator/sales/{sale.get('id')}/conclude", awa, {'seller_full_name': 'X', 'seller_id_number': 'Y'}); ok('acheteuse ne peut pas conclure', c != 200, d)
    c, d = call('PUT', f"/collaborator/sales/{sale.get('id')}/conclude", parc, {'seller_full_name': 'Parc Auto Riviera', 'seller_id_number': 'RCCM-1'}); ok('vente conclue, acte archivé', c == 200 and d.get('status') == 'conclue' and len(d.get('deed_sha256') or '') == 64, d)
    s, content = call('GET', f"/sales/{sale.get('id')}/deed", awa, raw=True); ok('acte PDF téléchargeable', s == 200 and content[:5] == b'%PDF-', (s, content[:80]))
    s, content = call('GET', f"/sales/{sale.get('id')}/deed", g1, raw=True); ok('acte refusé à un tiers', s in (401, 403, 404) or b'"code":40' in content[:60], (s, content[:80]))
    c, d = call('GET', f"/vehicles/{sportage.get('id')}"); ok('véhicule passé à vendu', c == 200 and d.get('status') == 'vendu', d)

    # --- admin + garage
    c, d = call('GET', '/backoffice/dashboard', adm); ok('tableau back-office', c == 200 and 'kyc_pending' in d, d)
    c, d = call('GET', '/backoffice/kyc', adm); ok('KYC en attente (Koffi)', c == 200 and len(d) >= 1, d)
    kyc = (d or [{}])[0] if c == 200 else {}
    c, d = call('PUT', f"/backoffice/kyc/{kyc.get('id')}", adm, {'decision': 'rejete'}); ok('rejet KYC sans motif refusé', c != 200, d)
    c, d = call('GET', '/backoffice/vehicles', adm); ok('véhicules soumis (Peugeot)', c == 200 and d.get('total', 0) >= 1, d)
    sub = (d.get('items') or [{}])[0] if c == 200 else {}
    c, d = call('PUT', f"/backoffice/vehicles/{sub.get('id')}/review", adm, {'decision': 'publie'}); ok('soumis->publié directement refusé', c != 200, d)
    c, d = call('PUT', f"/backoffice/vehicles/{sub.get('id')}/review", adm, {'decision': 'complet'}); ok('dossier complet', c == 200 and d.get('status') == 'complet', d)
    c, d = call('PUT', f"/backoffice/vehicles/{sub.get('id')}/review", adm, {'decision': 'publie'}); ok('publication', c == 200 and d.get('status') == 'publie', d)
    c, d = call('PUT', f"/backoffice/inspections/{insp.get('id')}/payment", adm, {'payment_reference': 'WAVE-123'}); ok('paiement confirmé -> garage désigné', c == 200 and d.get('status') == 'assignee' and d.get('garage'), d)
    gname = (d.get('garage') or {}).get('name', '') if c == 200 else ''
    gt, other = (g1, g2) if 'Marcory' in gname else (g2, g1)
    iid = insp.get('id')
    c, d = call('GET', '/garage/missions', gt); ok(f'mission visible du garage désigné ({gname})', c == 200 and any(m['id'] == iid for m in (d.get('items', d) if isinstance(d, dict) else d)), d)
    c, d = call('PUT', f'/garage/missions/{iid}/start', other); ok('autre garage refusé', c != 200, d)
    c, d = call('PUT', f'/garage/missions/{iid}/start', gt); ok('mission démarrée', c == 200 and d.get('status') == 'en_cours', d)
    grid = {p['code']: {'result': 'ok'} for s_ in tpl for p in s_['points']}
    first = tpl[0]['points'][0]['code'] if tpl else ''
    partial = dict(grid); partial[first] = {'result': 'non_verifie'}
    payload = {'obd_codes': ['P0420'], 'real_mileage_km': 99000, 'vin_verified': True, 'customs_verified': True, 'summary': 'RAS'}
    c, d = call('PUT', f'/garage/missions/{iid}/grid', gt, {**payload, 'grid': partial}); ok('grille enregistrée', c == 200, d)
    c, d = call('POST', f'/garage/missions/{iid}/report', gt, files={'file': ('r.pdf', 'application/pdf', PDF)}); ok('rapport déposé', c == 200 and d.get('status') == 'rapport_depose', d)
    c, d = call('PUT', f'/garage/missions/{iid}/certify', gt); ok('signature refusée (point non vérifié)', c != 200, d)
    grid[first] = {'result': 'defaut', 'note': 'fuite'}; grid[tpl[0]['points'][1]['code']] = {'result': 'a_surveiller'}
    c, d = call('PUT', f'/garage/missions/{iid}/grid', gt, {**payload, 'grid': grid}); ok('grille complétée', c == 200, d)
    c, d = call('PUT', f'/garage/missions/{iid}/certify', gt); ok('certifiée, score 99', c == 200 and d.get('status') == 'certifiee' and d.get('score') == 99, d)
    c, d = call('PUT', f'/garage/missions/{iid}/grid', gt, {**payload, 'grid': grid}); ok('plus modifiable après certification', c != 200, d)
    c, d = call('GET', f"/vehicles/{corolla.get('id')}"); ok('badge reporté sur la fiche publique', c == 200 and d.get('inspection_score') == 99 and d.get('inspected_by') == gname and d.get('vin_verified') is True, d)
    s, content = call('GET', f'/inspections/{iid}/report', awa, raw=True); ok('rapport PDF lisible par l\'acheteuse', s == 200 and content[:5] == b'%PDF-', (s, content[:80]))
    c, d = call('GET', f'/inspections/{iid}', awa); ok('grille visible après certification', c == 200 and isinstance(d.get('grid'), dict) and len(d['grid']) == 120, d)
    c, d = call('PUT', f"/backoffice/sales/{sale.get('id')}/commission", adm, {'status': 'payee'}); ok('commission payée avant validée refusée', c != 200, d)
    c, d = call('PUT', f"/backoffice/sales/{sale.get('id')}/commission", adm, {'status': 'validee'}); ok('commission validée', c == 200 and d.get('commission_status') == 'validee', d)
    # --- corrections après relecture
    def admin_api(path, token):
        req = urllib.request.Request(f'http://127.0.0.1:{st.port}/admin/api/v1{path}', headers={'Authorization': f'Bearer {token}'})
        try:
            with urllib.request.urlopen(req, timeout=30) as r: return r.status
        except urllib.error.HTTPError as e: return e.code
    ok('back-office technique refusé à une acheteuse', admin_api('/role/all', awa) in (401, 403), admin_api('/role/all', awa))
    ok('back-office technique ouvert à l\'admin', admin_api('/role/all', adm) == 200, admin_api('/role/all', adm))
    c, d = call('POST', '/backoffice/garages', adm, {'phone': '2250700000001', 'name': 'Faux garage', 'commune': 'Cocody'}); ok('admin ne peut pas se faire garage', c != 200, d)
    c, d = call('PUT', f"/collaborator/vehicles/{nv.get('id')}", adm, {'brand': 'Nissan', 'model': 'Qashqai', 'year': 2018, 'fuel': 'essence', 'transmission': 'automatique', 'mileage_km': 1, 'price': 9000000, 'commune': 'Cocody', 'origin': 'importe'}); ok('admin ne modifie pas le véhicule d\'un collaborateur', c != 200, d)
    c, d = call('POST', '/sales', awa, {'vehicle_id': swift.get('id'), 'agreed_price': 3900000, 'payment_method': 'virement', 'buyer_full_name': 'Awa Koné', 'buyer_id_number': 'C'}); ok('erreur de saisie en français', c != 200 and str(d.get('msg', '')).startswith('Données invalides'), d)
    s_, content = call('GET', f"/inspections/{encours.get('id')}/report", awa, raw=True); ok('rapport illisible par l\'acheteuse avant certification', s_ != 200 or b'"code":40' in content[:60], (s_, content[:60]))
    c, d = call('GET', '/garage/missions', gt); ms = d.get('items', []) if isinstance(d, dict) else d
    ok('VIN présent dans le résumé des missions', c == 200 and ms and 'vin' in (ms[0].get('vehicle') or {}), ms[:1])
    c, d = call('PUT', f"/backoffice/vehicles/{rav4.get('id')}/review", adm, {'decision': 'rejete', 'note': 'photo illisible'}); ok('retrait du RAV4 par l\'admin', c == 200 and d.get('status') == 'rejete', d)
    c, d = call('GET', '/collaborator/vehicles', parc); mine = d.get('items', []) if isinstance(d, dict) else d
    r = next((v for v in mine if v['id'] == rav4.get('id')), {})
    body = {k: r.get(k) for k in ('brand', 'model', 'year', 'fuel', 'transmission', 'price', 'commune', 'origin', 'vin', 'quartier', 'color', 'description')}
    body['mileage_km'] = 12000
    c, d = call('PUT', f"/collaborator/vehicles/{rav4.get('id')}", parc, {k: v for k, v in body.items() if v is not None}); ok('kilométrage modifié -> badge d\'inspection retiré', c == 200 and d.get('inspection_score') is None and d.get('vin_verified') is False, d)
    errs = [l for l in st.logs(600).splitlines() if 'Traceback' in l or ' 500 ' in l]
    ok('aucune erreur 500 dans le journal', not errs, errs[:5])
    if errs: print(st.logs(600)[-6000:])
print(f'\n{sum(res)}/{len(res)} contrôles passent')
