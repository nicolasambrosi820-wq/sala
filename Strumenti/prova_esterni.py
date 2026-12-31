# Prova pubblica su TestFlight con la chiave dei segreti. Il registro e' pubblico: non stampare mai mail, telefoni o nomi.
# MODO=stato guarda soltanto.
import os,sys,time,json,urllib.request,urllib.error,jwt
B='https://api.appstoreconnect.apple.com'; APP='com.nicolasambrosi.sala'
def tok(): n=int(time.time()); return jwt.encode({'iss':os.environ['ISSUER'],'iat':n,'exp':n+900,'aud':'appstoreconnect-v1'},os.environ['P8'],algorithm='ES256',headers={'kid':os.environ['ID']})
def api(m,p,d=None):
    q=urllib.request.Request(B+p,method=m,data=json.dumps(d).encode() if d else None,headers={'Authorization':'Bearer '+tok(),'Content-Type':'application/json'})
    try: r=urllib.request.urlopen(q).read(); return json.loads(r) if r else {}
    except urllib.error.HTTPError as e:
        for x in json.loads(e.read() or b'{}').get('errors',[]): print('::error::',m,p.split('?')[0],x.get('code'),x.get('title'))
        return None
c=lambda v:'si' if v else 'NO'
a=(api('GET',f'/v1/apps?filter[bundleId]={APP}') or {}).get('data') or sys.exit('app non trovata')
i=a[0]['id']; print('app trovata, lingua principale',a[0]['attributes'].get('primaryLocale'))
b=api('GET',f'/v1/builds?filter[app]={i}&sort=-uploadedDate&limit=4&include=preReleaseVersion,buildBetaDetail,betaAppReviewSubmission') or {}
for x in b.get('data',[]): print('build',x['attributes']['version'],x['attributes']['uploadedDate'],x['attributes']['processingState'],'scaduta',x['attributes']['expired'],'cifratura',x['attributes'].get('usesNonExemptEncryption'))
for x in b.get('included',[]): print('  ',x['type'],{k:v for k,v in x['attributes'].items() if k in('version','internalBuildState','externalBuildState','betaReviewState')})
for g in (api('GET',f'/v1/betaGroups?filter[app]={i}') or {}).get('data',[]): t=g['attributes']; print('gruppo','interno' if t['isInternalGroup'] else 'esterno','link',c(t.get('publicLinkEnabled')),'limite',t.get('publicLinkLimit'))
for l in (api('GET',f'/v1/apps/{i}/betaAppLocalizations') or {}).get('data',[]): t=l['attributes']; print('testi',t['locale'],'descrizione',c(t.get('description')),'mail',c(t.get('feedbackEmail')),'privacy',c(t.get('privacyPolicyUrl')))
t=((api('GET',f'/v1/apps/{i}/betaAppReviewDetail') or {}).get('data') or {}).get('attributes',{}); print('contatti revisione:',{k:c(t.get(k)) for k in('contactFirstName','contactLastName','contactPhone','contactEmail')},'accesso richiesto',t.get('demoAccountRequired'))
