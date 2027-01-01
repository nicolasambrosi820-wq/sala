import SceneKit
import UIKit

/// Superfici con la luce sfumata e la stanza riflessa dal vivo.
/// Una lampada grande in alto dà la luce, un'istantanea della stanza presa dal centro dà i riflessi: ogni raggio finisce nel punto giusto delle pareti.
final class Gloss {
    /// Dove si registrano i materiali creati adesso.
    static var current = Gloss.studio
    static let studio = Gloss()
    private(set) var lo = SCNVector3(-4.0, -1.25, -4.0), hi = SCNVector3(4.0, 4.0, 4.0), heart = SCNVector3(0.0, 0.6, 0.0), lamp = SCNVector3(1.4, 4.4, 3.8), day = 1.0
    private var atlas: Any = Gloss.still(false)
    private let all = NSHashTable<SCNMaterial>.weakObjects(), near = NSHashTable<SCNMaterial>.weakObjects()
    /// Le lampade accese: dove stanno e quanto fanno luce. Al massimo quattro, le altre non si notano.
    private var lamps: [SCNVector4] = []
    func light(_ l: [SCNVector4]) {
        let l = Array(l.sorted { $0.w > $1.w }.prefix(4))
        func same(_ a: SCNVector4, _ b: SCNVector4) -> Bool { a.x == b.x && a.y == b.y && a.z == b.z && a.w == b.w }
        if l.count == lamps.count, zip(l, lamps).allSatisfy({ same($0, $1) }) { return }
        lamps = l; for m in all.allObjects + near.allObjects { shine(m) }
    }
    private func shine(_ m: SCNMaterial) { for i in 0..<4 { m.setValue(NSValue(scnVector4: i < lamps.count ? lamps[i] : SCNVector4(0, 0, 0, 0)), forKey: "lume\(i)") } }
    /// La tinta dell'ora e la striscia di luce.
    private var hour = SCNVector3(1, 1, 1), led: (SCNVector3, SCNVector3, SCNVector4)?
    func tint(_ c: SCNVector3) { guard c.x != hour.x || c.y != hour.y || c.z != hour.z else { return }; hour = c; for m in all.allObjects + near.allObjects { mood(m) } }
    func strip(_ l: (SCNVector3, SCNVector3, SCNVector4)?) { if l == nil, led == nil { return }; led = l; for m in all.allObjects + near.allObjects { mood(m) } }
    /// Il sole che entra dalla finestra e cade sulle cose: verso e forza, poi centro e lato della finestra, poi davanzale, misure e da che parte è fuori.
    private var beam: [SCNVector4] = []
    func sunny(_ s: [SCNVector4]) {
        func same(_ a: SCNVector4, _ b: SCNVector4) -> Bool { a.x == b.x && a.y == b.y && a.z == b.z && a.w == b.w }
        if s.count == beam.count, zip(s, beam).allSatisfy({ same($0, $1) }) { return }
        beam = s; for m in all.allObjects + near.allObjects { mood(m) }
    }
    /// Nella serata col camino acceso la luce trema appena.
    private var blaze = false
    func fire(_ on: Bool) { guard on != blaze else { return }; blaze = on; for m in all.allObjects + near.allObjects { mood(m) } }
    private func mood(_ m: SCNMaterial) {
        m.setValue(NSNumber(value: Float(blaze ? 1 : 0)), forKey: "vampa")
        for (i, k) in ["sole", "vetroA", "vetroB"].enumerated() { m.setValue(NSValue(scnVector4: i < beam.count ? beam[i] : SCNVector4(0, 0, 0, 0)), forKey: k) }
        m.setValue(NSValue(scnVector3: hour), forKey: "ora"); let z = SCNVector3(0, 0, 0); m.setValue(NSValue(scnVector3: led?.0 ?? z), forKey: "ledA"); m.setValue(NSValue(scnVector3: led?.1 ?? z), forKey: "ledB"); m.setValue(NSValue(scnVector4: led?.2 ?? SCNVector4(0, 0, 0, 0)), forKey: "ledTinta")
    }
    /// Anche muri, pavimento e oggetti con un altro materiale prendono la luce delle lampade.
    @discardableResult func warm(_ m: SCNMaterial, from ground: UInt32? = nil) -> SCNMaterial {
        guard self !== Gloss.studio else { return m }
        // Il pavimento manda un po' del suo colore in basso sui muri: è quello che fa sembrare vera una stanza bianca col parquet.
        var up = SCNVector4(0, 0, 0, 0); if let h = ground { let c = [16, 8, 0].map { pow(Double(h >> UInt32($0) & 255) / 255, 2.2) }, top = max(0.05, c.max() ?? 1); up = SCNVector4(c[0] / top, c[1] / top, c[2] / top, 0.2) }
        m.shaderModifiers = [.fragment: "#pragma arguments\n" + Gloss.lampArgs + "float4 terra;\n#pragma body\n" + """
        float3 gP = (scn_frame.inverseViewTransform * float4(_surface.position, 1.0)).xyz;
        float3 gN = normalize((scn_frame.inverseViewTransform * float4(_surface.normal, 0.0)).xyz);
        if (dot(gN, (scn_frame.inverseViewTransform * float4(0.0, 0.0, 0.0, 1.0)).xyz - gP) < 0.0) { gN = -gN; }

        """ + Gloss.lampBody + "_output.color.rgb *= gEspo * (1.0 + gWarm + gSole * 0.9) * ora * mix(float3(1.0), terra.rgb, terra.w * exp(-max(0.0, gP.y) / 0.55));\n" + Gloss.grade]
        m.setValue(NSValue(scnVector4: up), forKey: "terra"); near.add(m); shine(m); mood(m); return m
    }
    /// Pavimento lucidato: la sua luce resta quella calcolata, sopra ci si specchia la stanza.
    func polish(_ m: SCNMaterial, _ rough: Double, _ shine: Double) -> SCNMaterial {
        guard self !== Gloss.studio else { return m }
        m.shaderModifiers = [.fragment: Gloss.mirrored]; m.setValue(NSNumber(value: Float(rough)), forKey: "ruvido"); m.setValue(NSNumber(value: Float(shine)), forKey: "lucido")
        all.add(m); push(m); self.shine(m); mood(m); return m
    }
    private static let mirrored = "#pragma arguments\n" + lampArgs + """
    texture2d<float, access::sample> specchio;
    float ruvido;
    float lucido;
    float potenza;
    float giorno;
    float3 sMin;
    float3 sMax;
    float3 cuore;
    float3 lampada;
    #pragma body

    """ + """
    constexpr sampler gSam(filter::linear, mip_filter::linear, address::clamp_to_edge);
    float metallo = 0.0;
    float3 gP = (scn_frame.inverseViewTransform * float4(_surface.position, 1.0)).xyz;
    float3 gN = float3(0.0, 1.0, 0.0);
    float3 gV = normalize((scn_frame.inverseViewTransform * float4(0.0, 0.0, 0.0, 1.0)).xyz - gP);

    """ + lampBody + """
    float gNV = max(0.001, dot(gN, gV));

    """ + envBody + """
    // La finestra è molto più chiara dei muri: nel riflesso si deve vedere.
    float gTop = max(gEnv.r, max(gEnv.g, gEnv.b));
    gEnv += smoothstep(0.9, 1.0, gTop) * 0.8 * giorno;
    // Le fughe e le venature scure riflettono meno del resto della doga.
    float gVena = 0.6 + 0.5 * smoothstep(0.02, 0.4, dot(_surface.diffuse.rgb, float3(0.3, 0.59, 0.11)));
    float gFr = (lucido + (1.0 - ruvido - lucido) * pow(1.0 - gNV, 5.0)) * gVena;
    // Dove sotto c'è un mobile il riflesso della finestra non arriva: lo dice l'ombra già calcolata.
    float gBuio = dot(_surface.multiply.rgb, float3(0.333));
    float gOmbra = 0.2 + 0.8 * gBuio * gBuio;
    _output.color.rgb = _output.color.rgb * gEspo * (1.0 + gWarm) * ora * (1.0 - gFr) + gEnv * gFr * gOmbra * ora;
    """ + "\n" + grade
    private static let lampArgs = "float4 lume0;\nfloat4 lume1;\nfloat4 lume2;\nfloat4 lume3;\nfloat3 ora;\nfloat3 ledA;\nfloat3 ledB;\nfloat4 ledTinta;\nfloat vampa;\nfloat4 sole;\nfloat4 vetroA;\nfloat4 vetroB;\n"
    /// Quanta luce calda arriva nel punto: cala col quadrato della distanza e con l'inclinazione della superficie.
    private static let lampBody = """
    float3 gWarm = float3(0.0);
    if (lume0.w > 0.0) {
        float4 gLumi[4] = { lume0, lume1, lume2, lume3 };
        float gSum = 0.0;
        for (int k = 0; k < 4; k++) {
            float3 gTo = gLumi[k].xyz - gP; float gFar = dot(gTo, gTo);
            gSum += gLumi[k].w * max(0.0, dot(gN, gTo / sqrt(gFar + 0.0001)) * 0.85 + 0.15) / (gFar + 0.3);
        }
        gWarm = float3(1.0, 0.8, 0.56) * gSum / (1.0 + gSum / 2.2);
    }
    if (vampa > 0.0) { float gTv = scn_frame.time; gWarm *= 1.0 + vampa * (0.055 * sin(gTv * 8.7) + 0.045 * sin(gTv * 14.3 + 1.0) + 0.03 * sin(gTv * 23.9)); }
    if (ledTinta.w > 0.0) {
        float3 gAB = ledB - ledA; float3 gPt = ledA + gAB * clamp(dot(gP - ledA, gAB) / max(0.0001, dot(gAB, gAB)), 0.0, 1.0) - gP;
        float gLd = dot(gPt, gPt); float gLs = ledTinta.w * (max(0.0, dot(gN, gPt / sqrt(gLd + 0.0001))) * 0.6 + 0.4) * 0.55 / (gLd + 0.09);
        gWarm += ledTinta.rgb * gLs / (1.0 + gLs / 3.2);
    }
    // Dal punto si risale verso il sole: se il raggio passa dal vetro, lì batte. Il pavimento ha già il suo, con le ombre dei mobili.
    float3 gSole = float3(0.0);
    // Col sole si espone per il chiaro, come in una foto: pavimento e tappeto attorno alla macchia restano più bassi, se no il sole non si vede.
    float gEspo = sole.w > 0.0 && gP.y <= 0.045 ? 0.8 : 1.0;
    if (sole.w > 0.0 && gP.y > 0.045) {
        float2 gFuori = float2(vetroA.w, -vetroA.z) * vetroB.w;
        float gVerso = max(0.05, dot(sole.xz, gFuori));
        float gVia = dot(vetroA.xy - gP.xz, gFuori) / gVerso;
        float3 gPassa = gP + sole.xyz * gVia;
        float gLato = abs(dot(gPassa.xz - vetroA.xy, vetroA.zw));
        float gAlto = abs(gPassa.y - vetroB.x - vetroB.z * 0.5);
        float gSfuma = 0.015 + 0.02 * max(0.0, gVia);
        float gDentro = (1.0 - smoothstep(vetroB.y * 0.5 - gSfuma, vetroB.y * 0.5 + gSfuma, gLato)) * (1.0 - smoothstep(vetroB.z * 0.5 - gSfuma, vetroB.z * 0.5 + gSfuma, gAlto)) * smoothstep(0.02 - gSfuma, 0.02 + gSfuma, gLato);
        gSole = float3(1.0, 0.86, 0.64) * sole.w * gDentro * smoothstep(0.0, 0.25, dot(gN, sole.xyz)) * max(0.0, dot(gN, sole.xyz)) * step(0.0, gVia);
        // La macchia di sole per terra fa da lampada: scalda dal basso muri e mobili vicini.
        float3 gMac = float3(vetroA.x, vetroB.x + vetroB.z * 0.5, vetroA.y); gMac -= sole.xyz * (gMac.y / max(0.1, sole.y));
        float3 gVer = gMac - gP; float gLon = max(0.05, dot(gVer, gVer));
        gSole += float3(1.0, 0.80, 0.56) * sole.w * 0.16 * vetroB.y * vetroB.z * clamp(0.25 + 0.75 * dot(gN, gVer / sqrt(gLon)), 0.0, 1.0) / (1.0 + 1.6 * gLon);
    }

    """

    /// Il nome dei materiali veri: legno, metallo, plastica. Gli schermi non ce l'hanno, e sono gli unici che si spengono.
    static let solid = "solido"
    func skin(_ hex: UInt32, _ rough: Double, metal: Double = 0, map: UIImage? = nil, zoom: Double = 1, baked: Bool = false, shine: Double = 0.04, cloth: Double = 0) -> SCNMaterial {
        let m = SCNMaterial(); m.name = Gloss.solid; m.lightingModel = .constant; m.isDoubleSided = true; m.diffuse.contents = UIColor(hex: hex)
        if let map { m.diffuse.contents = map; m.diffuse.wrapS = .mirror; m.diffuse.wrapT = .mirror; m.diffuse.mipFilter = .linear; m.diffuse.maxAnisotropy = 8; if zoom != 1 { m.diffuse.contentsTransform = SCNMatrix4MakeScale(Float(zoom), Float(zoom), 1) } }
        m.shaderModifiers = [.fragment: Gloss.code]; for (k, v) in [("ruvido", rough), ("metallo", metal), ("cotto", baked ? 1.0 : 0), ("lucido", shine), ("filo", cloth)] { m.setValue(NSNumber(value: Float(v)), forKey: k) }
        m.setValue(NSValue(scnVector3: SCNVector3Zero), forKey: "tinta"); all.add(m); push(m); self.shine(m); mood(m); return m
    }
    private func push(_ m: SCNMaterial) {
        for (k, v) in [("sMin", lo), ("sMax", hi), ("cuore", heart), ("lampada", lamp)] { m.setValue(NSValue(scnVector3: v), forKey: k) }
        let a = Double(lamp.x - heart.x), b = Double(lamp.y - heart.y), c = Double(lamp.z - heart.z); m.setValue(NSNumber(value: Float(0.51 * (a * a + b * b + c * c + 2))), forKey: "potenza"); m.setValue(NSNumber(value: Float(day)), forKey: "giorno")
        let p = SCNMaterialProperty(contents: atlas); p.mipFilter = .linear; p.wrapS = .clamp; p.wrapT = .clamp; m.setValue(p, forKey: "specchio")
    }
    func set(_ a: SCNVector3, _ b: SCNVector3, _ c: SCNVector3, _ l: SCNVector3, day d: Double) { lo = a; hi = b; heart = c; lamp = l; if d != day { atlas = Gloss.still(d < 1) }; day = d; for m in all.allObjects { push(m) } }

    /// Lo stesso pezzo in un altro colore: il modello è chiaro e qui prende la tinta.
    static func tint(_ n: SCNNode, _ hex: UInt32) { func lin(_ v: UInt32) -> Double { let c = Double(v & 255) / 255; return c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4) }; let v = NSValue(scnVector3: SCNVector3(lin(hex >> 16), lin(hex >> 8), lin(hex))); n.enumerateHierarchy { c, _ in c.geometry?.materials.forEach { $0.setValue(v, forKey: "tinta") } } }
    /// Vinile e CD: la luce corre attorno ai solchi e fa due lame che restano ferme mentre il disco gira. Sul CD si apre nei colori.
    func grooves(_ m: SCNMaterial, cd: Bool) { m.shaderModifiers = [.fragment: Gloss.code + Gloss.ring + (cd ? Gloss.rainbow : Gloss.sheen)] }
    private static let ring = """

    float3 dC = (scn_node.modelTransform * float4(0.0, 0.0, 0.0, 1.0)).xyz;
    float3 dU = normalize((scn_node.modelTransform * float4(0.0, 1.0, 0.0, 0.0)).xyz);
    float3 dR = gP - dC; dR -= dU * dot(dR, dU);
    float dFar = max(length(dR), 0.00001); dR /= dFar;
    float3 dT = cross(dU, dR);
    float dPiano = smoothstep(0.90, 0.98, abs(dot(gN, dU)));
    float3 dL1 = normalize(lampada - gP);
    float3 dL2 = normalize(float3(-0.55, 0.62, 0.56));
    float3 dH1 = normalize(dL1 + gV); float3 dH2 = normalize(dL2 + gV);
    float dS1 = 1.0 - dot(dT, dH1) * dot(dT, dH1);
    float dS2 = 1.0 - dot(dT, dH2) * dot(dT, dH2);

    """
    private static let sheen = """
    float dMm = dFar * 1000.0;
    float dSolco = smoothstep(59.5, 60.5, dMm) * (1.0 - smoothstep(145.0, 146.0, dMm));
    // Le pause tra le canzoni: qui i solchi si allargano e il disco è più scuro.
    float dPausa = min(min(abs(dMm - 129.0), abs(dMm - 112.0)), min(abs(dMm - 96.0), abs(dMm - 78.0)));
    dSolco *= 0.35 + 0.65 * smoothstep(0.25, 0.75, dPausa);
    // Righe fini, che spariscono da lontano prima di sfarfallare.
    float dFine = 1.0 - smoothstep(0.15, 0.6, fwidth(dMm));
    float dRiga = 1.0 + dFine * 0.30 * sin(dMm * 12.6) + 0.16 * sin(dMm * 1.9) * sin(dMm * 0.73 + 1.0);
    float dLuce = (pow(max(0.0, dS1), 140.0) * 0.20 + pow(max(0.0, dS2), 90.0) * 0.16 + pow(max(0.0, dS2), 14.0) * 0.035) * dRiga * dSolco * dPiano;
    _output.color.rgb += float3(1.0, 0.985, 0.96) * dLuce * ora;

    """
    private static let rainbow = """
    // Il passo della spirale è 1,6 millesimi di millimetro: fa da prisma.
    float3 dArco = float3(0.0);
    for (int k = 1; k <= 3; k++) {
        float dW1 = abs(dot(dR, dL1 + gV)) * 1600.0 / float(k); float dW2 = abs(dot(dR, dL2 + gV)) * 1600.0 / float(k);
        float3 dA = (float3(dW1) - float3(610.0, 540.0, 455.0)) / float3(48.0, 42.0, 36.0); float3 dB = (float3(dW2) - float3(610.0, 540.0, 455.0)) / float3(48.0, 42.0, 36.0);
        dArco += (exp(-dA * dA) * pow(max(0.0, dS1), 26.0) + exp(-dB * dB) * pow(max(0.0, dS2), 18.0) * 0.8) / float(k);
    }
    _output.color.rgb += (dArco * 0.55 + float3(pow(max(0.0, dS1), 160.0) * 0.25)) * dPiano * ora;

    """
    private static let code = "#pragma arguments\n" + lampArgs + """
    texture2d<float, access::sample> specchio;
    float ruvido;
    float metallo;
    float cotto;
    float lucido;
    float filo;
    float potenza;
    float giorno;
    float3 tinta;
    float3 sMin;
    float3 sMax;
    float3 cuore;
    float3 lampada;
    #pragma body

    """ + body
    /// Da che punto della stanza arriva il riflesso, e di che colore è.
    private static let envBody = """
    float3 gR = reflect(-gV, gN);
    float3 gQ = (mix(sMin, sMax, step(float3(0.0), gR)) - gP) / (gR + float3(0.00001));
    float gT = max(0.0, min(gQ.x, min(gQ.y, gQ.z)));
    float3 gDir = gP + gR * gT - cuore;
    float3 gA = abs(gDir);
    float gM; float gX; float gY; float2 gC;
    if (gA.x >= gA.y && gA.x >= gA.z) { gM = gA.x; gY = gDir.y; if (gDir.x > 0.0) { gX = gDir.z; gC = float2(0.0, 0.0); } else { gX = -gDir.z; gC = float2(1.0, 0.0); } }
    else if (gA.y >= gA.z) { gM = gA.y; gX = gDir.x; if (gDir.y > 0.0) { gY = gDir.z; gC = float2(2.0, 0.0); } else { gY = -gDir.z; gC = float2(0.0, 1.0); } }
    else { gM = gA.z; gY = gDir.y; if (gDir.z > 0.0) { gX = -gDir.x; gC = float2(1.0, 1.0); } else { gX = gDir.x; gC = float2(2.0, 1.0); } }
    float gLod = min(5.0, ruvido * 6.0);
    float gPad = min(0.2, 0.75 * exp2(gLod) / 512.0);
    float2 gUv = clamp(float2(0.5 + 0.5 * gX / gM, 0.5 - 0.5 * gY / gM), gPad, 1.0 - gPad);
    float3 gEnv = specchio.sample(gSam, (gC + gUv) / float2(3.0, 2.0), level(gLod)).rgb;

    """
    private static let body = """
    constexpr sampler gSam(filter::linear, mip_filter::linear, address::clamp_to_edge);
    float3 gP = (scn_frame.inverseViewTransform * float4(_surface.position, 1.0)).xyz;
    float3 gN = normalize((scn_frame.inverseViewTransform * float4(_surface.normal, 0.0)).xyz);
    float3 gE = (scn_frame.inverseViewTransform * float4(0.0, 0.0, 0.0, 1.0)).xyz;
    float3 gV = normalize(gE - gP);
    if (dot(gN, gV) < 0.0) { gN = -gN; }
    float3 gBase = _surface.diffuse.rgb * (tinta.x + tinta.y + tinta.z > 0.0 ? tinta : float3(1.0));
    if (filo > 0.0) {
        float3 gO = (scn_node.inverseModelTransform * float4(gP, 1.0)).xyz;
        float3 gW = abs((scn_node.inverseModelTransform * float4(gN, 0.0)).xyz);
        float2 gT2 = gW.x > gW.y && gW.x > gW.z ? gO.zy : (gW.y > gW.z ? gO.xz : gO.xy);
        float2 gPix = max(fwidth(gT2), float2(0.00001));
        float gMel = 0.0;
        float gFreq = 520.0; float gAmp = 0.17;
        for (int k = 0; k < 3; k++) {
            float gKeep = clamp(1.6 - 1.6 * max(gPix.x, gPix.y) * gFreq, 0.0, 1.0);
            float2 gA2 = floor(float2(gT2.x * gFreq, gT2.y * gFreq * 0.09)); float2 gB2 = floor(float2(gT2.x * gFreq * 0.09, gT2.y * gFreq));
            float gH1 = fract(sin(dot(gA2, float2(127.1, 311.7))) * 43758.5453); float gH2 = fract(sin(dot(gB2, float2(269.5, 183.3))) * 43758.5453);
            gMel += (gH1 + gH2 - 1.0) * gAmp * gKeep; gFreq *= 0.42; gAmp *= 0.72;
        }
        float gMax = max(gBase.r, max(gBase.g, gBase.b)); float gSat = (gMax - min(gBase.r, min(gBase.g, gBase.b))) / max(0.02, gMax);
        gBase *= 1.0 + filo * gMel * (1.0 - smoothstep(0.3, 0.5, gSat));
    }
    float3 gL = lampada - gP;
    float gD = dot(gL, gL);
    float gWrap = max(0.0, dot(gN, gL / sqrt(gD)) * 0.8 + 0.2);
    float gSky = 0.5 + 0.5 * gN.y;
    float gEdge = max(0.0, min(min(gP.x - sMin.x, sMax.x - gP.x), min(gP.z - sMin.z, sMax.z - gP.z)) + 0.02);
    float gAo = (1.0 - 0.45 * exp(-max(0.0, gP.y - sMin.y) / 0.16)) * (1.0 - 0.3 * exp(-gEdge / 0.22));
    float3 gIrr = (float3(1.12, 1.09, 1.05) * gWrap * potenza / (gD + 2.0) + mix(float3(0.2, 0.18, 0.16), float3(0.34, 0.36, 0.385), gSky)) * gAo * giorno;
    """ + lampBody + """
    float gNV = max(0.001, dot(gN, gV));
    float3 gF0 = mix(float3(lucido), gBase, metallo);
    float3 gF = gF0 + (max(float3(1.0 - ruvido), gF0) - gF0) * pow(1.0 - gNV, 5.0);

    """ + envBody + """
    gEnv = mix(mix(float3(dot(gEnv, float3(0.3, 0.59, 0.11))), gEnv, 0.35) * 0.72, gEnv, metallo);
    if (gR.y > 0.02) {
        float3 gH = gP + gR * ((lampada.y - gP.y) / gR.y) - lampada;
        float gS = 0.12 + ruvido * 2.6;
        gEnv += float3(1.0, 0.97, 0.92) * (1.0 - smoothstep(1.1, 1.1 + gS, abs(gH.x))) * (1.0 - smoothstep(0.75, 0.75 + gS, abs(gH.z))) * 7.0 * giorno / (1.0 + ruvido * 9.0);
    }
    if (cotto > 0.5) {
        // I neri di una cassa vera non sono mai spenti del tutto, e la forma si legge dai riflessi: due luci morbide che seguono chi guarda.
        float gLu = dot(gBase, float3(0.3, 0.59, 0.11));
        gBase += 0.006 * exp(-gLu / 0.045) * clamp(gLu / 0.0035, 0.0, 1.0);
        // Il bianco laccato arriva dalla cottura un po' grigio: i toni chiari senza colore tornano bianchi, i lati in ombra restano in ombra.
        float gHi = max(gBase.r, max(gBase.g, gBase.b)); float gTinta = (gHi - min(gBase.r, min(gBase.g, gBase.b))) / max(0.02, gHi);
        gBase *= 1.0 + 0.26 * smoothstep(0.42, 0.72, gLu) * (1.0 - smoothstep(0.12, 0.3, gTinta));
        float3 gRt = scn_frame.inverseViewTransform[0].xyz; float3 gUp = scn_frame.inverseViewTransform[1].xyz; float3 gBk = scn_frame.inverseViewTransform[2].xyz;
        float gWd = 0.006 + ruvido * ruvido * 0.45;
        gEnv += giorno * 1.5 * (exp((dot(gR, normalize(gBk * 0.55 - gRt * 0.62 + gUp * 0.56)) - 1.0) / gWd) + 0.5 * exp((dot(gR, normalize(gBk * 0.45 + gRt * 0.85 + gUp * 0.18)) - 1.0) / gWd));
    }
    float3 gCol = mix(gBase * (1.0 - metallo) * gIrr, gBase * giorno, cotto) * gEspo + gBase * (1.0 - metallo) * 0.3 * gWarm + gEnv * gF * mix(gAo, 1.0, cotto);
    gCol += gBase * (1.0 - metallo) * gSole * (cotto > 0.5 ? 0.6 : 1.0);
    _output.color = float4(gCol * ora, 1.0);

    """ + "if (cotto < 0.5) {\n" + grade + "}\n"
    /// Lo sviluppo, come in una foto: i mezzi toni prendono contrasto, i colori un filo di forza, bianco e nero restano dove sono.
    private static let grade = """
    { float3 gOltre = max(_output.color.rgb - 1.0, 0.0);
    float3 gFo = sqrt(clamp(_output.color.rgb, 0.0, 1.0));
    gFo = mix(gFo, gFo * gFo * (3.0 - 2.0 * gFo), 0.3); gFo *= gFo;
    float gGr = dot(gFo, float3(0.3, 0.59, 0.11));
    // Ombre un filo fredde, luci un filo calde, e quello che supera il bianco resta per l'alone.
    gFo *= mix(float3(0.965, 0.99, 1.045), float3(1.018, 1.003, 0.972), smoothstep(0.04, 0.62, gGr));
    _output.color.rgb = clamp(mix(float3(gGr), gFo, 1.1), 0.0, 1.0) + min(gOltre, 1.5); }

    """

    /// Studio neutro per quando la stanza non c'è: pareti chiare che sfumano, pavimento di legno.
    private static func still(_ dark: Bool) -> UIImage {
        let f = UIGraphicsImageRendererFormat.plain(); f.scale = 1; f.opaque = true; let S = 256.0
        return UIGraphicsImageRenderer(size: CGSize(width: S * 3, height: S * 2), format: f).image { c in
            let g = c.cgContext, s = CGColorSpaceCreateDeviceRGB()
            for k in 0..<6 {
                let qx = Double(k % 3), qy = Double(k / 3), r = CGRect(x: qx * S, y: qy * S, width: S, height: S); g.saveGState(); g.clip(to: r)
                if k == 2 { UIColor(hex: dark ? 0x25272C : 0xF4F6F8).setFill(); c.fill(r) } else if k == 3 { UIColor(hex: dark ? 0x2A241D : 0xC2A985).setFill(); c.fill(r) } else {
                    let cs = (dark ? [UIColor(hex: 0x30333A).cgColor, UIColor(hex: 0x23252A).cgColor, UIColor(hex: 0x2A241D).cgColor, UIColor(hex: 0x2A241D).cgColor] : [UIColor(hex: 0xF4F6F8).cgColor, UIColor(hex: 0xCFD3D8).cgColor, UIColor(hex: 0xA08C72).cgColor, UIColor(hex: 0xC2A985).cgColor]) as CFArray
                    g.drawLinearGradient(CGGradient(colorsSpace: s, colors: cs, locations: [0, 0.62, 0.66, 1])!, start: CGPoint(x: 0, y: qy * S), end: CGPoint(x: 0, y: qy * S + S), options: [])
                }
                g.restoreGState()
            }
        }
    }

    // Riflesso della stanza
    struct Tile { var p: [SIMD3<Double>]; var c: UInt32 }
    private var job = 0
    /// Disegna i sei lati di quello che si vede dal centro, con ogni cosa al suo posto. Fuori dal filo principale e senza toccare la scena: la vista non aspetta mai.
    func mirror(_ tiles: [Tile], done: @escaping () -> Void = {}) {
        job += 1; let mine = job, c = SIMD3(Double(heart.x), Double(heart.y), Double(heart.z))
        DispatchQueue.global(qos: .userInitiated).async {
            let i = Gloss.draw(tiles, c); DispatchQueue.main.async { guard self.job == mine else { done(); return }; self.atlas = i; for m in self.all.allObjects { self.push(m) }; done() }
        }
    }
    private static func draw(_ tiles: [Tile], _ eye: SIMD3<Double>) -> UIImage {
        let f = UIGraphicsImageRendererFormat.plain(); f.scale = 1; f.opaque = true; let S = 256.0
        // direzione, alto, destra: come le legge lo shader
        let look: [(SIMD3<Double>, SIMD3<Double>, SIMD3<Double>)] = [(SIMD3(1, 0, 0), SIMD3(0, 1, 0), SIMD3(0, 0, 1)), (SIMD3(-1, 0, 0), SIMD3(0, 1, 0), SIMD3(0, 0, -1)), (SIMD3(0, 1, 0), SIMD3(0, 0, 1), SIMD3(1, 0, 0)), (SIMD3(0, -1, 0), SIMD3(0, 0, -1), SIMD3(1, 0, 0)), (SIMD3(0, 0, 1), SIMD3(0, 1, 0), SIMD3(-1, 0, 0)), (SIMD3(0, 0, -1), SIMD3(0, 1, 0), SIMD3(1, 0, 0))]
        return UIGraphicsImageRenderer(size: CGSize(width: S * 3, height: S * 2), format: f).image { x in
            let g = x.cgContext
            for (k, q) in look.enumerated() {
                let ox = Double(k % 3) * S, oy = Double(k / 3) * S; g.saveGState(); g.clip(to: CGRect(x: ox, y: oy, width: S, height: S)); UIColor(hex: 0xE4DFD8).setFill(); x.fill(CGRect(x: ox, y: oy, width: S, height: S))
                for t in tiles {
                    var v = t.p.map { o -> SIMD3<Double> in let d = o - eye; return SIMD3((d * q.2).sum(), (d * q.1).sum(), (d * q.0).sum()) }, cut: [SIMD3<Double>] = []; let near = 0.04
                    for a in v.indices { let m = v[a], n = v[(a + 1) % v.count]; if m.z >= near { cut.append(m) }; if (m.z >= near) != (n.z >= near) { let h = (near - m.z) / (n.z - m.z); cut.append(m + (n - m) * h) } }
                    v = cut; if v.count < 3 { continue }; let b = UIBezierPath()
                    for (i, o) in v.enumerated() { let w = CGPoint(x: ox + (0.5 + 0.5 * o.x / o.z) * S, y: oy + (0.5 - 0.5 * o.y / o.z) * S); if i == 0 { b.move(to: w) } else { b.addLine(to: w) } }
                    b.close(); UIColor(hex: t.c).setFill(); b.fill()
                }
                g.restoreGState()
            }
        }
    }
}

extension Mesh {
    /// Profilo tornito attorno all'asse che guarda avanti. `flat` stende la trama dritta, come un tessuto vero; `shift` la centra.
    static func turn(_ p: [(Double, Double)], _ m: SCNMaterial, flat: Double = 0, shift: Double = 0, stretch: Double = 1, pivot: Double = 0) -> SCNNode {
        let S = 96; var q = Mesh()
        for j in p.indices {
            let a = p[max(0, j - 1)], b = p[min(p.count - 1, j + 1)], tr = b.0 - a.0, tz = b.1 - a.1, l = max(1e-9, hypot(tr, tz)), nr = tz / l, nz = -tr / l
            for i in 0...S { let t = Double(i) / Double(S) * 2 * .pi, c = cos(t), s = sin(t); q.p.append(SCNVector3(p[j].0 * c, p[j].0 * s, p[j].1)); q.n.append(SCNVector3(nr * c, nr * s, nz)); let e = stretch == 1 ? p[j].0 : pivot + (p[j].0 - pivot) / stretch; q.uv.append(flat > 0 ? CGPoint(x: shift + e * c * flat, y: shift - e * s * flat * (shift > 0 ? 1 : -1)) : CGPoint(x: Double(i) / Double(S), y: Double(j) / Double(p.count))) }
        }
        for j in 0..<(p.count - 1) { for i in 0..<S { let a = Int32(j * (S + 1) + i), b = a + Int32(S + 1); q.idx += [a, a + 1, b + 1, a, b + 1, b] } }
        return SCNNode(q.geometry(m))
    }
    struct Hole { var x: Double; var y: Double; var a: Double; var b: Double; var square = false
        func edge(_ t: Double) -> Double { let c = abs(cos(t)) / a, s = abs(sin(t)) / b, p = square ? 9.0 : 2; return pow(pow(c, p) + pow(s, p), -1 / p) } }
    /// Mobile della cassa: lati arrotondati e frontale bucato, così i coni stanno dentro davvero. Misure dal basso al centro.
    static func shell(_ w: Double, _ h: Double, _ d: Double, _ r0: Double, _ holes: [Hole], _ body: SCNMaterial, _ front: SCNMaterial, bow: Double = 0, lean: Double = 0, taper: Double = 0, bevel: Double = 0, open: Bool = false) -> SCNNode {
        let r = min(r0, min(w, min(h, d)) * 0.45), M = 6, x0 = -w / 2 + r, x1 = w / 2 - r, y0 = r, y1 = h - r; var a = Mesh(), f = Mesh(); let n = (M + 1) * 4
        func loop(_ q: Double, _ z: Double, _ ca: Double, _ sa: Double, _ inset: Double = 0) {
            for (sx, sy, t0) in [(1.0, 1.0, 0.0), (-1, 1, 1), (-1, -1, 2), (1, -1, 3)] { for i in 0...M {
                let t = (t0 + Double(i) / Double(M)) * .pi / 2, c = cos(t), s = sin(t), x = sx * (w / 2 - r - inset) + c * (r - q), y = sy * (h / 2 - r) + s * (r - q)
                a.p.append(SCNVector3(x, y + h / 2, z)); a.n.append(SCNVector3(c * ca, s * ca, sa)); a.uv.append(abs(s) > 0.8 ? CGPoint(x: z / 0.9, y: x / 0.9) : CGPoint(x: y / 0.9, y: z / 0.9)) } }
        }
        for i in stride(from: M, through: 0, by: -1) { let t = Double(i) / Double(M) * .pi / 2; loop(r * (1 - cos(t)), -d / 2 + r * (1 - sin(t)), cos(t), -sin(t)) }
        let extra = bow > 0 ? 14 : 0; for i in 0..<extra { loop(0, -d / 2 + r + (d - 2 * r) * Double(i + 1) / Double(extra + 1), 1, 0) }
        if bevel > 0 { loop(0, d / 2 - bevel * 1.15, 1, 0) } // spigoli davanti tagliati in diagonale
        for i in 0...M { let t = Double(i) / Double(M) * .pi / 2; if bevel > 0 { loop(r * (1 - cos(t)), d / 2 - bevel * 1.15 * (1 - Double(i) / Double(M)), 0.75, 0.66, bevel * Double(i) / Double(M)) } else { loop(r * (1 - cos(t)), d / 2 - r * (1 - sin(t)), cos(t), sin(t)) } }
        for j in 0..<(2 * M + 1 + extra + (bevel > 0 ? 1 : 0)) { for i in 0..<n { let p = Int32(j * n + i), q = Int32(j * n + (i + 1) % n), k = Int32(n); a.idx += [p, q, q + k, p, q + k, p + k] } }
        let back = SCNVector3(0, 0, -1), z4 = [CGPoint(x: y0 / 0.9, y: x0 / 0.9), CGPoint(x: y0 / 0.9, y: x1 / 0.9), CGPoint(x: y1 / 0.9, y: x1 / 0.9), CGPoint(x: y1 / 0.9, y: x0 / 0.9)]
        if !open || holes.isEmpty { a.quad(SCNVector3(x0, y0, -d / 2), SCNVector3(x1, y0, -d / 2), SCNVector3(x1, y1, -d / 2), SCNVector3(x0, y1, -d / 2), back, z4) }
        let fx0 = x0 + bevel, fx1 = x1 - bevel; func v(_ x: Double, _ y: Double) -> Int32 { f.p.append(SCNVector3(x, y, d / 2)); f.n.append(SCNVector3(0, 0, 1)); f.uv.append(CGPoint(x: y / 0.9, y: x / 0.9)); return Int32(f.p.count - 1) }
        let wide = w > h * 1.25, cs = holes.sorted { wide ? $0.x < $1.x : $0.y < $1.y }; var lo = wide ? fx0 : y0
        if cs.isEmpty { f.quad(SCNVector3(fx0, y0, d / 2), SCNVector3(fx1, y0, d / 2), SCNVector3(fx1, y1, d / 2), SCNVector3(fx0, y1, d / 2), SCNVector3(0, 0, 1), z4) }
        for (i, c) in cs.enumerated() {
            let top = wide ? c.x + c.a : c.y + c.b; var end = wide ? fx1 : y1; if i + 1 < cs.count { let e = cs[i + 1]; end = (top + (wide ? e.x - e.a : e.y - e.b)) / 2 }
            let R = wide ? (lo, y0, end, y1) : (fx0, lo, fx1, end); lo = end; var ang = (0..<72).map { Double($0) / 72 * 2 * .pi }
            for (cx, cy) in [(R.0, R.1), (R.2, R.1), (R.2, R.3), (R.0, R.3)] { let t = atan2(cy - c.y, cx - c.x); ang.append(t < 0 ? t + 2 * .pi : t) }; ang.sort(); var ring: [Int32] = [], out: [Int32] = []
            for t in ang { let dx = cos(t), dy = sin(t), e = c.edge(t); let kx: Double = dx > 1e-9 ? (R.2 - c.x) / dx : dx < -1e-9 ? (R.0 - c.x) / dx : 99, ky: Double = dy > 1e-9 ? (R.3 - c.y) / dy : dy < -1e-9 ? (R.1 - c.y) / dy : 99, k = max(e, min(kx, ky)); ring.append(v(c.x + dx * e, c.y + dy * e)); out.append(v(c.x + dx * k, c.y + dy * k)) }
            for k in ang.indices { let q = (k + 1) % ang.count; f.idx += [ring[k], out[k], out[q], ring[k], out[q], ring[q]] }
            // Tavola passante: il bordo del foro ha il suo spessore.
            if open { for k in ang.indices { let q = (k + 1) % ang.count, A = f.p[Int(ring[k])], B = f.p[Int(ring[q])], z = Float(d), t = (ang[k] + ang[q]) / 2, u = Double(k) * 0.05; a.quad(A, B, SCNVector3(B.x, B.y, B.z - z), SCNVector3(A.x, A.y, A.z - z), SCNVector3(-cos(t), -sin(t), 0), [CGPoint(x: u, y: 0), CGPoint(x: u + 0.05, y: 0), CGPoint(x: u + 0.05, y: 1), CGPoint(x: u, y: 1)]) } }
        }
        if open, !holes.isEmpty { let n = Int32(f.p.count), old = f.idx; for i in 0..<Int(n) { let q = f.p[i]; f.p.append(SCNVector3(q.x, q.y, q.z - Float(d))); f.n.append(SCNVector3(0, 0, -1)); f.uv.append(f.uv[i]) }; for i in stride(from: 0, to: old.count, by: 3) { f.idx += [old[i] + n, old[i + 2] + n, old[i + 1] + n] } }
        if taper > 0 { for q in a.p.indices { a.p[q].z *= Float(1 - taper * Double(a.p[q].y) / h) }; for q in f.p.indices { f.p[q].z *= Float(1 - taper * Double(f.p[q].y) / h); f.n[q] = SCNVector3(0, taper * d / 2 / h, 1) } }
        if bow > 0 || lean > 0 { a.bend(d, bow, lean); f.bend(d, bow, lean) }
        let g = SCNNode(); g.add(SCNNode(a.geometry(body)), SCNNode(f.geometry(front))); return g
    }
    /// Stringe i fianchi verso il retro con una curva e inclina tutto all'indietro. Le normali seguono la forma vera.
    mutating func bend(_ d: Double, _ bow: Double, _ lean: Double) {
        for i in p.indices {
            let x = Double(p[i].x), y = Double(p[i].y), z = Double(p[i].z), t = max(0, (d / 2 - z) / d), s = 1 - bow * t * t, ds = 2 * bow * t / d
            p[i] = SCNVector3(x * s, y, z - lean * y)
            let nx = Double(n[i].x) / s, nz = Double(n[i].z) - x * ds * nx, ny = Double(n[i].y) + lean * nz, l = max(1e-9, (nx * nx + ny * ny + nz * nz).squareRoot()); n[i] = SCNVector3(nx / l, ny / l, nz / l)
        }
    }
    /// Corpo tondo che sta in piedi: cilindro, ovale, capsula o sfera. `k` 2 è un'ellisse, più alto è più squadrato; `r` smussa sopra e sotto.
    static func round(_ w: Double, _ h: Double, _ d: Double, k: Double = 2, r r0: Double, _ m: SCNMaterial, zoom: Double = 1) -> SCNNode {
        let S = 96, M = 12, a = w / 2, b = d / 2, r = min(r0, min(h / 2, min(a, b))); var q = Mesh(), rows: [(q: Double, y: Double, c: Double, s: Double)] = []
        for i in 0...M { let t = Double(i) / Double(M) * .pi / 2; rows.append((r * (1 - sin(t)), r * (1 - cos(t)), sin(t), -cos(t))) }
        for i in 0...M { let t = Double(i) / Double(M) * .pi / 2; rows.append((r * (1 - cos(t)), h - r * (1 - sin(t)), cos(t), sin(t))) }
        for o in rows { var run = 0.0, last: (Double, Double)?
            for i in 0...S {
                let t = Double(i) / Double(S) * 2 * .pi, c = cos(t), s = sin(t), f = pow(pow(abs(c), k) + pow(abs(s), k), -1 / k), x = c * f, z = s * f
                var nx = pow(abs(x), k - 1) * (x < 0 ? -1.0 : 1) / a, nz = pow(abs(z), k - 1) * (z < 0 ? -1.0 : 1) / b; let l = max(1e-9, hypot(nx, nz)); nx /= l; nz /= l
                if let u = last { run += hypot(x * a - u.0, z * b - u.1) }; last = (x * a, z * b)
                q.p.append(SCNVector3(x * (a - o.q), o.y, z * (b - o.q))); q.n.append(SCNVector3(nx * o.c, o.s, nz * o.c)); q.uv.append(CGPoint(x: run * zoom, y: o.y * zoom))
            }
        }
        for j in 0..<(rows.count - 1) { for i in 0..<S { let e = Int32(j * (S + 1) + i), g = e + Int32(S + 1); q.idx += [e, g, g + 1, e, g + 1, e + 1] } }
        for (j, y, s) in [(0, 0.0, -1.0), (rows.count - 1, h, 1.0)] {
            let mid = Int32(q.p.count); q.p.append(SCNVector3(0, y, 0)); q.n.append(SCNVector3(0, s, 0)); q.uv.append(.zero)
            for i in 0...S { let e = q.p[j * (S + 1) + i]; q.p.append(e); q.n.append(SCNVector3(0, s, 0)); q.uv.append(CGPoint(x: Double(e.x) * zoom, y: Double(e.z) * zoom)) }
            for i in 0..<S { q.idx += [mid, mid + 1 + Int32(i), mid + 2 + Int32(i)] }
        }
        return SCNNode(q.geometry(m))
    }
}
