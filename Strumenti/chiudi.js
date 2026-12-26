// Chiude l'ipa con una password: node Strumenti/chiudi.js Sala.ipa cartella numero
// La password arriva solo dall'ambiente (segreto IPA_PASSWORD di GitHub): mai scritta qui, mai stampata.
// Formato: "SALA1" + sale 16 + iv 12 + dati AES-256-GCM + sigillo 16. Chiave: PBKDF2-SHA256.
const fs = require('fs'), path = require('path'), c = require('crypto')
const GIRI = 1000000, PEZZO = 45e6, [, , file, dir, build] = process.argv, pw = (process.env.IPA_PASSWORD || '').normalize('NFC')
// Il file chiuso lo può scaricare chiunque: una password corta si indovina per tentativi.
if (pw.length < 16) { console.error(pw ? 'IPA_PASSWORD è troppo corta: almeno 16 caratteri.' : 'Manca il segreto IPA_PASSWORD: senza password non pubblico niente.'); process.exit(1) }
if (!file) process.exit(0)
const sale = c.randomBytes(16), iv = c.randomBytes(12), k = c.pbkdf2Sync(pw, sale, GIRI, 32, 'sha256'), a = c.createCipheriv('aes-256-gcm', k, iv), testa = Buffer.from('SALA1')
a.setAAD(testa)
const out = Buffer.concat([testa, sale, iv, a.update(fs.readFileSync(file)), a.final(), a.getAuthTag()]), parti = []
fs.mkdirSync(dir, { recursive: true })
for (let i = 0; i * PEZZO < out.length; i++) { const n = `Sala.chiusa.${i}`; fs.writeFileSync(path.join(dir, n), out.subarray(i * PEZZO, (i + 1) * PEZZO)); parti.push(n) }
fs.writeFileSync(path.join(dir, 'info.json'), JSON.stringify({ build: Number(build) || 0, parti, peso: out.length }))
console.log(`Chiusa: ${parti.length} file, ${(out.length / 1e6).toFixed(1)} MB`)
