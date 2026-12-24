"""Parcours d'AutomaCI joués contre l'API réelle : `python D:/agentsys/agentsys.py parcours automaci`.

Couvre les règles du CONTRAT.md : catalogue et cote, droits par rôle, séquestre, essais,
inspection (paiement, garage, grille, rapport, certification), cession, back-office.
"""


def jouer(p):
    # --- public
    c, d = p.call('GET', '/vehicles'); p.ok('catalogue public : 20 publiés, tous avec photo', c == 200 and d.get('total') == 20 and all(v.get('photos') for v in d.get('items', [])), d)
    items = d.get('items', []) if c == 200 else []
    p.ok('mis en avant en tête', items and items[0].get('is_featured'), items[:1])
    by = {(v['brand'], v['model'], v['year']): v for v in items}
    rav4 = by.get(('Toyota', 'RAV4', 2019), {}); corolla = by.get(('Toyota', 'Corolla', 2016), {}); sportage = by.get(('Kia', 'Sportage', 2018), {}); swift = by.get(('Suzuki', 'Swift', 2017), {}); merc = by.get(('Mercedes', 'C200', 2015), {})
    c, d = p.call('GET', '/vehicles?inspected_only=true'); p.ok('filtre inspectés : 2', c == 200 and d.get('total') == 2, d)
    c, d = p.call('GET', '/vehicles?brand=Toyota&price_max=7000000'); p.ok('filtre marque+prix : 2', c == 200 and d.get('total') == 2, d)
    c, d = p.call('GET', '/vehicles/brands'); p.ok('marques', c == 200 and any(b['brand'] == 'Toyota' for b in d), d)
    c, d = p.call('GET', '/vehicles/cote?brand=Toyota&model=Corolla&year=2016'); p.ok('cote Corolla 2016', c == 200 and d.get('count') == 3 and d.get('median') == 6900000, d)
    c, d = p.call('GET', '/vehicles/cote?brand=Suzuki&model=Swift&year=2017'); p.ok('cote insuffisante -> null', c == 200 and d.get('median') is None, d)
    c, d = p.call('GET', f"/vehicles/{rav4.get('id')}"); p.ok('fiche RAV4 : inspection 92 publique', c == 200 and (d.get('inspection') or {}).get('score') == 92 and d.get('inspection_score') == 92, d)
    c, d = p.call('GET', '/inspections/grid-template'); p.ok('grille 8 x 15', c == 200 and len(d) == 8 and all(len(s['points']) == 15 for s in d), d)
    tpl = d if c == 200 else []
    c, d = p.call('GET', '/collaborator/vehicles'); p.ok('anonyme refusé (401)', c == 401, (c, d))
    c, d = p.call('GET', '/vehicles/7'); p.ok('véhicule non publié invisible (404)', c == 404, (c, d))

    # --- comptes
    awa = p.login('2250700000002'); parc = p.login('2250700000003'); adm = p.login('2250700000001'); g1 = p.login('2250700000005'); g2 = p.login('2250700000006')
    p.ok('connexions (5 comptes)', all([awa, parc, adm, g1, g2]))
    c, d = p.call('GET', '/auth/me', awa); p.ok('auth/me rôles', c == 200 and 'roles' in d, d)
    c, d = p.call('GET', '/backoffice/dashboard', awa); p.ok('acheteuse refusée au back-office (401/403)', c in (401, 403), (c, d))
    c, d = p.call('GET', '/collaborator/dashboard', awa); p.ok('acheteuse refusée espace collaborateur (401/403)', c in (401, 403), (c, d))
    c, d = p.call('GET', '/garage/missions', parc); p.ok('collaborateur refusé espace garage (401/403)', c in (401, 403), (c, d))

    # --- acheteuse
    c, d = p.call('GET', '/test-drives/mine', awa); p.ok('essais d\'Awa', c == 200 and len(d) >= 1, d)
    c, d = p.call('GET', '/inspections/mine', awa); p.ok('inspections d\'Awa (2)', c == 200 and len(d) == 2, d)
    encours = next((i for i in (d if c == 200 else []) if i['status'] == 'en_cours'), {})
    c, d = p.call('GET', f"/inspections/{encours.get('id')}", awa); p.ok('inspection en cours : frise, grille masquée', c == 200 and len(d.get('timeline', [])) == 6 and d.get('grid') is None, d)
    c, d = p.call('GET', '/sales/mine', awa); p.ok('ventes d\'Awa', c == 200 and len(d) == 1, d)
    c, d = p.call('GET', '/alerts', awa); p.ok('alertes', c == 200 and len(d) == 1, d)
    c, d = p.call('GET', '/vehicles/favorites', awa); p.ok('favoris (2)', c == 200 and len(d) == 2, d)
    c, d = p.call('PUT', f"/vehicles/{corolla.get('id')}/favorite", awa, {'favorite': True}); p.ok('ajout favori', c == 200 and d.get('is_favorite') is True, d)
    c, d = p.call('POST', '/sales', awa, {'vehicle_id': sportage.get('id'), 'agreed_price': 11000000, 'payment_method': 'virement', 'buyer_full_name': 'Awa Koné', 'buyer_id_number': 'CI001'}); p.ok('vente > 5 M sans séquestre refusée', c != 200, d)
    c, d = p.call('POST', '/sales', awa, {'vehicle_id': sportage.get('id'), 'agreed_price': 11000000, 'payment_method': 'sequestre', 'buyer_full_name': 'Awa Koné', 'buyer_id_number': 'CI001'}); p.ok('vente avec séquestre ouverte, commission 275 000', c == 200 and d.get('commission_amount') == 275000, d)
    sale = d if c == 200 else {}
    c, d = p.call('POST', '/sales', awa, {'vehicle_id': sportage.get('id'), 'agreed_price': 11000000, 'payment_method': 'sequestre', 'buyer_full_name': 'A', 'buyer_id_number': 'C'}); p.ok('2e vente ouverte sur le même véhicule refusée', c != 200, d)
    c, d = p.call('POST', '/test-drives', awa, {'vehicle_id': merc.get('id'), 'kind': 'video_whatsapp', 'scheduled_at': '2027-03-01T10:00:00Z'}); p.ok('demande d\'essai', c == 200 and d.get('status') == 'demande', d)
    td = d if c == 200 else {}
    c, d = p.call('POST', '/test-drives', awa, {'vehicle_id': merc.get('id'), 'kind': 'essai', 'scheduled_at': '2027-03-02T10:00:00Z'}); p.ok('2e essai actif refusé', c != 200, d)
    c, d = p.call('POST', '/inspections', awa, {'vehicle_id': corolla.get('id')}); p.ok('commande inspection (35 000)', c == 200 and d.get('status') == 'commandee' and d.get('price') == 35000, d)
    insp = d if c == 200 else {}

    # --- collaborateur
    c, d = p.call('GET', '/collaborator/dashboard', parc); p.ok('tableau collaborateur', c == 200 and 'vehicles_by_status' in d, d)
    c, d = p.call('GET', '/collaborator/vehicles', parc); p.ok('ses 24 véhicules', c == 200 and (d.get('total') if isinstance(d, dict) else len(d)) == 24, d)
    c, d = p.call('PUT', f"/collaborator/test-drives/{td.get('id')}/status", parc, {'status': 'effectue'}); p.ok('saut demande->effectué refusé', c != 200, d)
    c, d = p.call('PUT', f"/collaborator/test-drives/{td.get('id')}/status", parc, {'status': 'confirme'}); p.ok('essai confirmé', c == 200 and d.get('status') == 'confirme', d)
    c, d = p.call('POST', '/collaborator/vehicles', parc, {'brand': 'Nissan', 'model': 'Qashqai', 'year': 2018, 'fuel': 'essence', 'transmission': 'automatique', 'mileage_km': 70000, 'price': 9000000, 'commune': 'Cocody', 'origin': 'importe'}); p.ok('création véhicule brouillon', c == 200 and d.get('status') == 'brouillon', d)
    nv = d if c == 200 else {}
    c, d = p.call('POST', f"/collaborator/vehicles/{nv.get('id')}/photos", parc, files={'file': ('a.png', 'image/png', p.PNG)}); p.ok('envoi photo', c == 200 and len(d.get('photos', [])) == 1, d)
    key = (d.get('photos') or [''])[0] if c == 200 else ''
    s, content = p.call('GET', f'/media/{key}', raw=True); p.ok('photo servie par /media', s == 200 and content[:4] == p.PNG[:4], (s, key))
    c, d = p.call('POST', f"/collaborator/vehicles/{nv.get('id')}/documents", parc, body={'kind': 'carte_grise', 'latitude': '5.35', 'longitude': '-4.0'}, files={'file': ('cg.pdf', 'application/pdf', p.PDF)}); p.ok('pièce archivée avec SHA-256', c == 200 and len(d.get('sha256', '')) == 64, d)
    c, d = p.call('GET', f"/collaborator/vehicles/{nv.get('id')}/documents", parc); p.ok('pièces manquantes (dont douane car importé)', c == 200 and 'douane' in d.get('missing', []) and 'carte_grise' not in d.get('missing', []), d)
    c, d = p.call('POST', f"/collaborator/vehicles/{nv.get('id')}/submit", parc); p.ok('soumission incomplète refusée', c != 200, d)
    c, d = p.call('PUT', f"/collaborator/sales/{sale.get('id')}/conclude", awa, {'seller_full_name': 'X', 'seller_id_number': 'Y'}); p.ok('acheteuse ne peut pas conclure', c != 200, d)
    c, d = p.call('PUT', f"/collaborator/sales/{sale.get('id')}/conclude", parc, {'seller_full_name': 'Parc Auto Riviera', 'seller_id_number': 'RCCM-1'}); p.ok('vente conclue, acte archivé', c == 200 and d.get('status') == 'conclue' and len(d.get('deed_sha256') or '') == 64, d)
    s, content = p.call('GET', f"/sales/{sale.get('id')}/deed", awa, raw=True); p.ok('acte PDF téléchargeable', s == 200 and content[:5] == b'%PDF-', (s, content[:80]))
    s, content = p.call('GET', f"/sales/{sale.get('id')}/deed", g1, raw=True); p.ok('acte refusé à un tiers', s in (401, 403, 404), (s, content[:80]))
    c, d = p.call('GET', f"/vehicles/{sportage.get('id')}"); p.ok('véhicule passé à vendu', c == 200 and d.get('status') == 'vendu', d)

    # --- admin + garage
    c, d = p.call('GET', '/backoffice/dashboard', adm); p.ok('tableau back-office', c == 200 and 'kyc_pending' in d, d)
    c, d = p.call('GET', '/backoffice/kyc', adm); p.ok('KYC en attente (Koffi)', c == 200 and len(d) >= 1, d)
    kyc = (d or [{}])[0] if c == 200 else {}
    c, d = p.call('PUT', f"/backoffice/kyc/{kyc.get('id')}", adm, {'decision': 'rejete'}); p.ok('rejet KYC sans motif refusé', c != 200, d)
    c, d = p.call('GET', '/backoffice/vehicles', adm); p.ok('véhicules soumis (Peugeot)', c == 200 and d.get('total', 0) >= 1, d)
    sub = (d.get('items') or [{}])[0] if c == 200 else {}
    c, d = p.call('PUT', f"/backoffice/vehicles/{sub.get('id')}/review", adm, {'decision': 'publie'}); p.ok('soumis->publié directement refusé', c != 200, d)
    c, d = p.call('PUT', f"/backoffice/vehicles/{sub.get('id')}/review", adm, {'decision': 'complet'}); p.ok('dossier complet', c == 200 and d.get('status') == 'complet', d)
    c, d = p.call('PUT', f"/backoffice/vehicles/{sub.get('id')}/review", adm, {'decision': 'publie'}); p.ok('publication', c == 200 and d.get('status') == 'publie', d)
    c, d = p.call('PUT', f"/backoffice/inspections/{insp.get('id')}/payment", adm, {'payment_reference': 'WAVE-123'}); p.ok('paiement confirmé -> garage désigné', c == 200 and d.get('status') == 'assignee' and d.get('garage'), d)
    gname = (d.get('garage') or {}).get('name', '') if c == 200 else ''
    gt, other = (g1, g2) if 'Marcory' in gname else (g2, g1)
    iid = insp.get('id')
    c, d = p.call('GET', '/garage/missions', gt); p.ok(f'mission visible du garage désigné ({gname})', c == 200 and any(m['id'] == iid for m in (d.get('items', d) if isinstance(d, dict) else d)), d)
    c, d = p.call('PUT', f'/garage/missions/{iid}/start', other); p.ok('autre garage refusé', c != 200, d)
    c, d = p.call('PUT', f'/garage/missions/{iid}/start', gt); p.ok('mission démarrée', c == 200 and d.get('status') == 'en_cours', d)
    grid = {p['code']: {'result': 'ok'} for s_ in tpl for p in s_['points']}
    first = tpl[0]['points'][0]['code'] if tpl else ''
    partial = dict(grid); partial[first] = {'result': 'non_verifie'}
    payload = {'obd_codes': ['P0420'], 'real_mileage_km': 99000, 'vin_verified': True, 'customs_verified': True, 'summary': 'RAS'}
    c, d = p.call('PUT', f'/garage/missions/{iid}/grid', gt, {**payload, 'grid': partial}); p.ok('grille enregistrée', c == 200, d)
    c, d = p.call('POST', f'/garage/missions/{iid}/report', gt, files={'file': ('r.pdf', 'application/pdf', p.PDF)}); p.ok('rapport déposé', c == 200 and d.get('status') == 'rapport_depose', d)
    c, d = p.call('PUT', f'/garage/missions/{iid}/certify', gt); p.ok('signature refusée (point non vérifié)', c != 200, d)
    grid[first] = {'result': 'defaut', 'note': 'fuite'}; grid[tpl[0]['points'][1]['code']] = {'result': 'a_surveiller'}
    c, d = p.call('PUT', f'/garage/missions/{iid}/grid', gt, {**payload, 'grid': grid}); p.ok('grille complétée', c == 200, d)
    c, d = p.call('PUT', f'/garage/missions/{iid}/certify', gt); p.ok('certifiée, score 99', c == 200 and d.get('status') == 'certifiee' and d.get('score') == 99, d)
    c, d = p.call('PUT', f'/garage/missions/{iid}/grid', gt, {**payload, 'grid': grid}); p.ok('plus modifiable après certification', c != 200, d)
    c, d = p.call('GET', f"/vehicles/{corolla.get('id')}"); p.ok('badge reporté sur la fiche publique', c == 200 and d.get('inspection_score') == 99 and d.get('inspected_by') == gname and d.get('vin_verified') is True, d)
    s, content = p.call('GET', f'/inspections/{iid}/report', awa, raw=True); p.ok('rapport PDF lisible par l\'acheteuse', s == 200 and content[:5] == b'%PDF-', (s, content[:80]))
    c, d = p.call('GET', f'/inspections/{iid}', awa); p.ok('grille visible après certification', c == 200 and isinstance(d.get('grid'), dict) and len(d['grid']) == 120, d)
    c, d = p.call('PUT', f"/backoffice/sales/{sale.get('id')}/commission", adm, {'status': 'payee'}); p.ok('commission payée avant validée refusée', c != 200, d)
    c, d = p.call('PUT', f"/backoffice/sales/{sale.get('id')}/commission", adm, {'status': 'validee'}); p.ok('commission validée', c == 200 and d.get('commission_status') == 'validee', d)
    # --- corrections après relecture
    p.ok('back-office technique refusé à une acheteuse', p.admin_status('/role/all', awa) in (401, 403), p.admin_status('/role/all', awa))
    p.ok('back-office technique ouvert à l\'admin', p.admin_status('/role/all', adm) == 200, p.admin_status('/role/all', adm))
    c, d = p.call('POST', '/backoffice/garages', adm, {'phone': '2250700000001', 'name': 'Faux garage', 'commune': 'Cocody'}); p.ok('admin ne peut pas se faire garage', c != 200, d)
    c, d = p.call('PUT', f"/collaborator/vehicles/{nv.get('id')}", adm, {'brand': 'Nissan', 'model': 'Qashqai', 'year': 2018, 'fuel': 'essence', 'transmission': 'automatique', 'mileage_km': 1, 'price': 9000000, 'commune': 'Cocody', 'origin': 'importe'}); p.ok('admin ne modifie pas le véhicule d\'un collaborateur', c != 200, d)
    c, d = p.call('POST', '/sales', awa, {'vehicle_id': swift.get('id'), 'agreed_price': 3900000, 'payment_method': 'virement', 'buyer_full_name': 'Awa Koné', 'buyer_id_number': 'C'}); p.ok('erreur de saisie en français', c != 200 and str(d.get('msg', '')).startswith('Données invalides'), d)
    s_, content = p.call('GET', f"/inspections/{encours.get('id')}/report", awa, raw=True); p.ok('rapport illisible par l\'acheteuse avant certification', s_ != 200, (s_, content[:60]))
    c, d = p.call('GET', '/garage/missions', gt); ms = d.get('items', []) if isinstance(d, dict) else d
    p.ok('VIN présent dans le résumé des missions', c == 200 and ms and 'vin' in (ms[0].get('vehicle') or {}), ms[:1])
    c, d = p.call('PUT', f"/backoffice/vehicles/{rav4.get('id')}/review", adm, {'decision': 'rejete', 'note': 'photo illisible'}); p.ok('retrait du RAV4 par l\'admin', c == 200 and d.get('status') == 'rejete', d)
    c, d = p.call('GET', '/collaborator/vehicles', parc); mine = d.get('items', []) if isinstance(d, dict) else d
    r = next((v for v in mine if v['id'] == rav4.get('id')), {})
    body = {k: r.get(k) for k in ('brand', 'model', 'year', 'fuel', 'transmission', 'price', 'commune', 'origin', 'vin', 'quartier', 'color', 'description')}
    body['mileage_km'] = 12000
    c, d = p.call('PUT', f"/collaborator/vehicles/{rav4.get('id')}", parc, {k: v for k, v in body.items() if v is not None}); p.ok('kilométrage modifié -> badge d\'inspection retiré', c == 200 and d.get('inspection_score') is None and d.get('vin_verified') is False, d)
