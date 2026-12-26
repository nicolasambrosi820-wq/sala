#!/usr/bin/env python3
# Controlla che ogni testo dentro L("...") abbia la sua riga inglese in App/en.txt. Uso: python3 Strumenti/testi.py
import glob, os, re, sys
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))

def literal(s, i):
    """Legge un testo Swift che comincia dopo le virgolette in s[i]: torna chiave e testi annidati."""
    key, inner = "", []
    while s[i] != '"':
        if s[i] == "\\" and s[i + 1] == "(":
            depth, i, start = 1, i + 2, i + 2
            while depth:
                if s[i] == '"': i = literal(s, i + 1)[1]; continue
                depth += {"(": 1, ")": -1}.get(s[i], 0); i += 1
            key += "{}"; inner.append(s[start:i - 1])
        elif s[i] == "\\": key += {"n": "\\n", '"': '"', "\\": "\\"}.get(s[i + 1], s[i + 1]); i += 2
        else: key += s[i]; i += 1
    return key, i + 1

have = {}
for l in open("App/en.txt", encoding="utf-8"):
    p = l.rstrip("\n").split("\t", 1)
    if len(p) == 2: have[p[0]] = p[1]
bad = 0
# Formati di altri programmi, sigle e nomi propri: uguali in tutte le lingue.
same = ("  sub{}", "  livello:", "# Catena", "\\n# Coeff", "Preamp:", "Filter {}", "Fs {}", "Volkswagen")
for f in sorted(glob.glob("App/**/*.swift", recursive=True)):
    t = open(f, encoding="utf-8").read()
    for m in re.finditer(r'(?<![\w.])L\("', t):
        k = literal(t, m.end())[0]
        if k not in have and not k.startswith(same): print(f"{f}:{t.count(chr(10), 0, m.start()) + 1}\tmanca\t{k}"); bad += 1
for k, v in have.items():
    if "{" not in v and k.count("{}") or v.count("{") != k.count("{"): 
        if k.count("{}") < v.count("{"): print("valori in più\t" + k); bad += 1
print("testi:", len(have), "mancanti:", bad); sys.exit(1 if bad else 0)
