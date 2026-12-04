// Copito: nieve en el escritorio del Mac.
//
// - La nieve que cae la anima Core Animation (CAEmitterLayer) en la GPU.
// - La nieve cuaja sobre el borde superior de las ventanas. Si mueves una
//   ventana, su montoncito se cae. Si pasas el cursor por encima, lo apartas.
// - En diciembre y hasta Reyes, un saludo escrito con nieve en el escritorio, una
//   vez al día. Si haces clic en él, esconde una sorpresa.
// - Opción + clic en el copo del menú: secretos.
//
// Coste: la única tarea periódica es leer la lista de ventanas (posiciones, sin
// títulos ni contenido, así que no pide permisos) unas pocas veces por segundo.

import AppKit
import ApplicationServices
import AVFoundation
import SwiftUI
import CoreAudio
import CoreText
import IOKit.ps
import ServiceManagement

// MARK: - Ajustes

enum Intensity: Int, CaseIterable {
    case suave = 0, normal, ventisca
    var title: String { [L("Suave", "Light"), "Normal", L("Ventisca", "Blizzard")][rawValue] }
    var factor: Float { [0.45, 1.0, 2.2][rawValue] }
    /// Altura máxima del montoncito sobre las ventanas, en puntos.
    var maxPile: CGFloat { [9, 13, 18][rawValue] }
}

enum Placement: Int, CaseIterable {
    case behind = 0, everywhere
    var title: String { [L("Detrás de las ventanas", "Behind windows"), L("Por todas partes", "Everywhere")][rawValue] }
}

enum Wind: Int, CaseIterable {
    case left = -1, none = 0, right = 1
    var title: String {
        switch self {
        case .left: return L("Hacia la izquierda", "To the left")
        case .none: return L("Sin viento", "No wind")
        case .right: return L("Hacia la derecha", "To the right")
        }
    }
}

enum Prefs {
    static let d = UserDefaults.standard

    static func registerDefaults() {
        d.register(defaults: [
            "enabled": true,
            "intensity": Intensity.normal.rawValue,
            "placement": Placement.everywhere.rawValue,
            "wind": Wind.none.rawValue,
            "batterySaver": true,
            "accumulate": true,
            "message": "",
            "lastNoteDay": "",
            "eggIndex": 0,
            "visitors": true,
            "snowballs": 0,
            "sounds": true,
            "wallpaper": "",
            "wallpaperInit": false,
            "originalWallpaper": "",
            "artScale": 100,
            "offSeasonOverride": false,
            "thawedYear": 0,
            "welcomeDone": false,
            "adventOpened": "",
            "autoPause": true,
            "icicles": true,
            "frost": true,
            "mischief": true,
            "mischiefDay": "",
            "mischiefKind": "",
            "mischiefUndone": false,
            "mischiefMessage": 0,
            "stormUntil": 0.0,
        ])
    }

    /// Tamaño de los dibujos (visitas, muñecos, árboles), en porcentaje.
    static var artScalePercent: Int {
        get { max(50, min(200, d.integer(forKey: "artScale"))) }
        set { d.set(newValue, forKey: "artScale") }
    }
    static var artScale: CGFloat { CGFloat(artScalePercent) / 100 }
    static var offSeasonOverride: Bool {
        get { d.bool(forKey: "offSeasonOverride") }
        set { d.set(newValue, forKey: "offSeasonOverride") }
    }
    static var thawedYear: Int {
        get { d.integer(forKey: "thawedYear") }
        set { d.set(newValue, forKey: "thawedYear") }
    }
    static var welcomeDone: Bool {
        get { d.bool(forKey: "welcomeDone") }
        set { d.set(newValue, forKey: "welcomeDone") }
    }
    static var adventOpened: String {
        get { d.string(forKey: "adventOpened") ?? "" }
        set { d.set(newValue, forKey: "adventOpened") }
    }
    /// Copito, la mascota, y su trastada de cada noche.
    static var mischief: Bool {
        get { d.bool(forKey: "mischief") }
        set { d.set(newValue, forKey: "mischief") }
    }
    static var icicles: Bool {
        get { d.bool(forKey: "icicles") }
        set { d.set(newValue, forKey: "icicles") }
    }
    static var frost: Bool {
        get { d.bool(forKey: "frost") }
        set { d.set(newValue, forKey: "frost") }
    }
    static var autoPause: Bool {
        get { d.bool(forKey: "autoPause") }
        set { d.set(newValue, forKey: "autoPause") }
    }

    static var enabled: Bool {
        get { d.bool(forKey: "enabled") }
        set { d.set(newValue, forKey: "enabled") }
    }
    static var intensity: Intensity {
        get { Intensity(rawValue: d.integer(forKey: "intensity")) ?? .normal }
        set { d.set(newValue.rawValue, forKey: "intensity") }
    }
    static var placement: Placement {
        get { Placement(rawValue: d.integer(forKey: "placement")) ?? .everywhere }
        set { d.set(newValue.rawValue, forKey: "placement") }
    }
    static var wind: Wind {
        get { Wind(rawValue: d.integer(forKey: "wind")) ?? .none }
        set { d.set(newValue.rawValue, forKey: "wind") }
    }
    static var batterySaver: Bool {
        get { d.bool(forKey: "batterySaver") }
        set { d.set(newValue, forKey: "batterySaver") }
    }
    static var accumulate: Bool {
        get { d.bool(forKey: "accumulate") }
        set { d.set(newValue, forKey: "accumulate") }
    }
    static var message: String {
        get { d.string(forKey: "message") ?? "" }
        set { d.set(newValue, forKey: "message") }
    }
    static var wallpaper: String {
        get { d.string(forKey: "wallpaper") ?? "" }
        set { d.set(newValue, forKey: "wallpaper") }
    }
    static var wallpaperInit: Bool {
        get { d.bool(forKey: "wallpaperInit") }
        set { d.set(newValue, forKey: "wallpaperInit") }
    }
    static var originalWallpaper: String {
        get { d.string(forKey: "originalWallpaper") ?? "" }
        set { d.set(newValue, forKey: "originalWallpaper") }
    }
    static var sounds: Bool {
        get { d.bool(forKey: "sounds") }
        set { d.set(newValue, forKey: "sounds") }
    }
    static var snowballs: Int {
        get { d.integer(forKey: "snowballs") }
        set { d.set(newValue, forKey: "snowballs") }
    }
    static var visitors: Bool {
        get { d.bool(forKey: "visitors") }
        set { d.set(newValue, forKey: "visitors") }
    }
    static var eggIndex: Int {
        get { d.integer(forKey: "eggIndex") }
        set { d.set(newValue, forKey: "eggIndex") }
    }
    static var lastNoteDay: String {
        get { d.string(forKey: "lastNoteDay") ?? "" }
        set { d.set(newValue, forKey: "lastNoteDay") }
    }
}

let debugEnabled = ProcessInfo.processInfo.environment["COPITO_DEBUG"] != nil
func dlog(_ msg: @autoclosure () -> String) {
    if debugEnabled { print("[copito] " + msg()); fflush(stdout) }
}

/// Registro pequeño en ~/Library/Logs/Copito.log para diagnosticar en Macs de otros
/// (lo recoge "Diagnose Copito.command"). Sin datos personales; se recorta solo.
enum DiagLog {
    static let url = FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("Logs/Copito.log")
    private static let formatter: DateFormatter = {
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd HH:mm:ss"; return f
    }()
    static func note(_ msg: String) {
        dlog(msg)
        let line = "\(formatter.string(from: Date())) \(msg)\n"
        let fm = FileManager.default
        if let attrs = try? fm.attributesOfItem(atPath: url.path), (attrs[.size] as? Int ?? 0) > 200_000 {
            try? fm.removeItem(at: url)
        }
        if let h = try? FileHandle(forWritingTo: url) {
            h.seekToEndOfFile(); h.write(Data(line.utf8)); try? h.close()
        } else {
            try? fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? Data(line.utf8).write(to: url)
        }
    }
}

// MARK: - Energía

func isOnBattery() -> Bool {
    guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
          let type = IOPSGetProvidingPowerSourceType(info)?.takeUnretainedValue()
    else { return false }
    return (type as String) == "Battery Power"
}

/// Carga de la batería (0…1), o nil si el Mac no tiene batería.
func batteryLevel() -> CGFloat? {
    guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
          let list = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef] else { return nil }
    for src in list {
        guard let d = IOPSGetPowerSourceDescription(info, src)?.takeUnretainedValue() as? [String: Any],
              let cur = d[kIOPSCurrentCapacityKey] as? Int, let max = d[kIOPSMaxCapacityKey] as? Int, max > 0 else { continue }
        return CGFloat(cur) / CGFloat(max)
    }
    return nil
}

/// ¿Está el micrófono en uso por alguna app (videollamada, grabación)? No necesita permisos.
func microphoneInUse() -> Bool {
    var device = AudioObjectID(0)
    var size = UInt32(MemoryLayout<AudioObjectID>.size)
    var addr = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDefaultInputDevice,
                                          mScope: kAudioObjectPropertyScopeGlobal,
                                          mElement: kAudioObjectPropertyElementMain)
    guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, &size, &device) == noErr,
          device != 0 else { return false }
    var running: UInt32 = 0
    size = UInt32(MemoryLayout<UInt32>.size)
    addr.mSelector = kAudioDevicePropertyDeviceIsRunningSomewhere
    guard AudioObjectGetPropertyData(device, &addr, 0, nil, &size, &running) == noErr else { return false }
    return running != 0
}

/// Idioma: español si el Mac está en español; si no, inglés.
/// Se puede forzar en el menú: "" automático, "es" o "en".
var spanishUI: Bool {
    switch UserDefaults.standard.string(forKey: "language") ?? "" {
    case "es": return true
    case "en": return false
    default: return Locale.preferredLanguages.first?.lowercased().hasPrefix("es") ?? false
    }
}
@inline(__always) func L(_ es: String, _ en: String) -> String { spanishUI ? es : en }

/// Fecha "de calendario" de Copito. Para probar, se puede simular otro día desde los
/// secretos (se guarda como "MM-dd"); la hora es siempre la real.
func copitoToday() -> Date {
    let now = Date()
    guard let sim = UserDefaults.standard.string(forKey: "simulatedDay"), sim.count == 5,
          let m = Int(sim.prefix(2)), let d = Int(sim.suffix(2)) else { return now }
    let cal = Calendar.current
    var c = cal.dateComponents([.year, .month, .day, .hour, .minute, .second], from: now)
    // Enero simulado desde diciembre: es el año siguiente.
    if m == 1 && c.month == 12 { c.year = (c.year ?? 2026) + 1 }
    c.month = m
    c.day = d
    return cal.date(from: c) ?? now
}

/// Temporada de Copito: todo diciembre y hasta Reyes.
func inSeason(_ date: Date = copitoToday()) -> Bool {
    let c = Calendar.current.dateComponents([.month, .day], from: date)
    return c.month == 12 || (c.month == 1 && (c.day ?? 0) <= 6)
}

/// Forma de un carámbano colgando desde (x, y) hacia abajo: ancho arriba, se afila de
/// forma irregular (con pequeños abultamientos de hielo) y acaba en una punta algo curvada.
func addIcicle(_ path: CGMutablePath, x: CGFloat, y: CGFloat, length: CGFloat, width: CGFloat, seed: CGFloat = 0) {
    let n = 10
    var left: [CGPoint] = [], right: [CGPoint] = []
    for i in 0...n {
        let t = CGFloat(i) / CGFloat(n)
        let bulge = 1 + 0.16 * sin(t * 11 + seed * 7) * (1 - t)
        let hw = width / 2 * pow(1 - t, 0.8) * bulge
        let cx = x + sin(t * 2.6 + seed * 3) * width * 0.18 * t
        let yy = y - length * t
        left.append(CGPoint(x: cx - hw, y: yy))
        right.append(CGPoint(x: cx + hw * 0.92, y: yy))
    }
    path.move(to: left[0])
    for i in 1...n {
        let a = left[i - 1], b = left[i]
        path.addQuadCurve(to: CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2), control: a)
    }
    path.addLine(to: left[n])
    for i in stride(from: n, to: 0, by: -1) {
        let a = right[i], b = right[i - 1]
        path.addQuadCurve(to: CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2), control: a)
    }
    path.addLine(to: right[0])
    path.closeSubpath()
}

/// Brillo: una línea fina por el lado izquierdo del carámbano.
func addIcicleShine(_ path: CGMutablePath, x: CGFloat, y: CGFloat, length: CGFloat, width: CGFloat, seed: CGFloat = 0) {
    path.move(to: CGPoint(x: x - width * 0.18, y: y - 1))
    path.addQuadCurve(to: CGPoint(x: x - width * 0.02 + sin(seed * 3) * width * 0.1, y: y - length * 0.6),
                      control: CGPoint(x: x - width * 0.22, y: y - length * 0.3))
}
let iceColor = CGColor(red: 0.84, green: 0.93, blue: 1.0, alpha: 0.92)

/// Los carámbanos, al caer, van tocando Jingle Bells nota a nota en un glockenspiel.
/// (James Lord Pierpont, 1857: dominio público.) Si pasa un rato sin notas, vuelve a empezar.
enum JingleBells {
    private static let melody = Array("eeeeeeegcde" + "fffffeeeeddedg" + "eeeeeeegcde" + "fffffeeeggfdc").map(String.init)
    private static var index = 0
    private static var last: CFTimeInterval = 0

    static func play(volume: Float = 0.5, pan: Float = 0, delay: TimeInterval = 0) {
        let now = CACurrentMediaTime()
        if now - last > 8 { index = 0 }
        last = now
        Sounds.shared.play("glock_" + melody[index], volume: volume, pan: pan, delay: delay)
        index = (index + 1) % melody.count
    }
}

func savingPower() -> Bool {
    Prefs.batterySaver && (isOnBattery() || ProcessInfo.processInfo.isLowPowerModeEnabled)
}

// El callback de IOKit es una función C: no puede capturar nada, así que avisa
// por NotificationCenter.
let powerChangedNotification = Notification.Name("CopitoPowerChanged")
func powerSourceCallback(_ context: UnsafeMutableRawPointer?) {
    NotificationCenter.default.post(name: powerChangedNotification, object: nil)
}

func smoothstep(_ a: CGFloat, _ b: CGFloat, _ x: CGFloat) -> CGFloat {
    let t = min(1, max(0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)
}

let snowWhite = CGColor(red: 0.97, green: 0.98, blue: 1.0, alpha: 1)
let snowEdge = CGColor(red: 0.80, green: 0.86, blue: 0.96, alpha: 1)
let snowShadow = CGColor(red: 0.10, green: 0.16, blue: 0.35, alpha: 1)

// MARK: - Copos

func bitmapContext(_ size: Int) -> CGContext? {
    CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
              space: CGColorSpaceCreateDeviceRGB(),
              bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
}

/// Copo lejano: un punto difuminado.
func makeSoftFlake() -> CGImage? {
    let size = 64
    guard let ctx = bitmapContext(size) else { return nil }
    let cs = CGColorSpaceCreateDeviceRGB()
    let colors = [
        CGColor(red: 1, green: 1, blue: 1, alpha: 1),
        CGColor(red: 0.93, green: 0.96, blue: 1, alpha: 0.85),
        CGColor(red: 0.70, green: 0.78, blue: 0.92, alpha: 0),
    ] as CFArray
    guard let g = CGGradient(colorsSpace: cs, colors: colors, locations: [0, 0.45, 1]) else { return nil }
    let c = CGPoint(x: CGFloat(size) / 2, y: CGFloat(size) / 2)
    ctx.drawRadialGradient(g, startCenter: c, startRadius: 0, endCenter: c,
                           endRadius: CGFloat(size) / 2, options: [])
    return ctx.makeImage()
}

/// Copo cercano: un cristal de seis brazos con ramitas.
func makeCrystal(branchiness: CGFloat) -> CGImage? {
    let size = 96
    guard let ctx = bitmapContext(size) else { return nil }
    let c = CGPoint(x: CGFloat(size) / 2, y: CGFloat(size) / 2)
    let r = CGFloat(size) * 0.40
    let white = CGColor(red: 1, green: 1, blue: 1, alpha: 1)
    ctx.setShadow(offset: .zero, blur: 4, color: CGColor(red: 0.85, green: 0.92, blue: 1, alpha: 0.9))
    ctx.setStrokeColor(white)
    ctx.setFillColor(white)
    ctx.setLineCap(.round)
    for i in 0..<6 {
        let a = CGFloat(i) * .pi / 3 + .pi / 2
        let dir = CGPoint(x: cos(a), y: sin(a))
        ctx.setLineWidth(5)
        ctx.move(to: c)
        ctx.addLine(to: CGPoint(x: c.x + dir.x * r, y: c.y + dir.y * r))
        ctx.strokePath()
        ctx.setLineWidth(3.5)
        for f in [0.45, 0.72] as [CGFloat] {
            let b = CGPoint(x: c.x + dir.x * r * f, y: c.y + dir.y * r * f)
            let len = r * branchiness * (1.05 - f)
            for s in [-1.0, 1.0] as [CGFloat] {
                let ba = a + s * 0.75
                ctx.move(to: b)
                ctx.addLine(to: CGPoint(x: b.x + cos(ba) * len, y: b.y + sin(ba) * len))
            }
        }
        ctx.strokePath()
    }
    ctx.fillEllipse(in: CGRect(x: c.x - 6, y: c.y - 6, width: 12, height: 12))
    return ctx.makeImage()
}

/// Estrella dorada de cinco puntas, para Nochebuena y la "lluvia de estrellas".
func makeStar() -> CGImage? {
    let size = 96
    guard let ctx = bitmapContext(size) else { return nil }
    let c = CGPoint(x: CGFloat(size) / 2, y: CGFloat(size) / 2)
    let outer = CGFloat(size) * 0.42, inner = outer * 0.45
    let path = CGMutablePath()
    for i in 0..<10 {
        let r = i % 2 == 0 ? outer : inner
        let a = CGFloat(i) * .pi / 5 + .pi / 2
        let p = CGPoint(x: c.x + cos(a) * r, y: c.y + sin(a) * r)
        if i == 0 { path.move(to: p) } else { path.addLine(to: p) }
    }
    path.closeSubpath()
    ctx.setShadow(offset: .zero, blur: 8, color: CGColor(red: 1, green: 0.85, blue: 0.4, alpha: 0.95))
    ctx.addPath(path)
    ctx.setFillColor(CGColor(red: 1, green: 0.86, blue: 0.45, alpha: 1))
    ctx.fillPath()
    return ctx.makeImage()
}

let softFlake = makeSoftFlake()
let crystalA = makeCrystal(branchiness: 0.55)
let crystalB = makeCrystal(branchiness: 0.85)
let goldStar = makeStar()

/// Modos secretos (Opción + clic en el copo del menú, o el Día de los Inocentes).
enum SnowMode {
    case normal, giant, upsideDown, starfall
}

/// Nochebuena desde las 20:00 y todo el día de Navidad: alguna estrella dorada entre los copos.
func isChristmasNight(_ date: Date = copitoToday()) -> Bool {
    let c = Calendar.current.dateComponents([.month, .day, .hour], from: date)
    return (c.month == 12 && c.day == 24 && (c.hour ?? 0) >= 20) || (c.month == 12 && c.day == 25)
}

// MARK: - Nieve que cae

final class SnowField {
    let layer = CAEmitterLayer()
    var mode: SnowMode = .normal
    var festive = false
    private var size: CGSize = .zero
    private var gusting = false

    private struct Depth {
        let name: String
        let image: CGImage?
        let scale: CGFloat
        let speed: CGFloat   // puntos por segundo
        let alpha: CGFloat
        let rate: Float      // copos por segundo por cada 1000 pt de ancho
        let spin: CGFloat
    }
    private let depths: [Depth] = [
        Depth(name: "far", image: softFlake, scale: 0.08, speed: 32, alpha: 0.55, rate: 9, spin: 0),
        Depth(name: "mid", image: softFlake, scale: 0.14, speed: 52, alpha: 0.85, rate: 5, spin: 0),
        Depth(name: "nearA", image: crystalA, scale: 0.15, speed: 74, alpha: 0.95, rate: 1.1, spin: 0.6),
        Depth(name: "nearB", image: crystalB, scale: 0.19, speed: 84, alpha: 0.95, rate: 0.6, spin: 0.5),
    ]

    init(size: CGSize) {
        layer.birthRate = 0
        // Arranca con la pantalla ya nevada en vez de empezar vacía.
        layer.beginTime = CACurrentMediaTime() - 20
        configure(size: size, wind: Prefs.wind)
    }

    private func windAccel(_ d: Depth, _ wind: Wind) -> CGFloat {
        CGFloat(wind.rawValue) * 14 * (d.speed / 52)
    }

    /// Recrea los copos. Solo al cambiar viento, pantalla o modo.
    func configure(size: CGSize, wind: Wind) {
        self.size = size
        let w = size.width, h = size.height
        let windDir = CGFloat(wind.rawValue)
        let up = mode == .upsideDown
        layer.frame = CGRect(origin: .zero, size: size)
        layer.emitterShape = .line
        // Con viento, el emisor es más ancho y se desplaza a barlovento para que
        // no quede una esquina sin nieve.
        layer.emitterPosition = CGPoint(x: w / 2 - windDir * w * 0.3, y: up ? -20 : h + 20)
        layer.emitterSize = CGSize(width: w * (wind == .none ? 1.2 : 1.7), height: 1)

        let widthFactor = Float(max(w, 400) / 1000)
        var cells = depths.map { d -> CAEmitterCell in
            let c = CAEmitterCell()
            c.name = d.name
            c.contents = d.image
            c.birthRate = d.rate * widthFactor
            c.velocity = d.speed
            c.velocityRange = d.speed * 0.3
            // Hacia abajo (en macOS la y crece hacia arriba); hacia arriba en modo "al revés".
            c.emissionLongitude = up ? .pi / 2 : -.pi / 2
            c.emissionRange = .pi / 12
            c.yAcceleration = up ? 3 : -3
            c.xAcceleration = windAccel(d, wind)
            let giant: CGFloat = (mode == .giant && d.name.hasPrefix("near")) ? 3.2 : 1
            c.scale = d.scale * giant
            c.scaleRange = d.scale * 0.3 * giant
            c.color = CGColor(gray: 1, alpha: d.alpha)
            c.alphaRange = 0.15
            c.spin = 0
            c.spinRange = d.spin
            // Vida justa para cruzar la pantalla: ningún copo invisible gastando GPU.
            c.lifetime = Float((h + 60) / (d.speed * 0.7))
            return c
        }
        if mode == .starfall || festive {
            let c = CAEmitterCell()
            c.name = "star"
            c.contents = goldStar
            c.birthRate = (mode == .starfall ? 4 : 0.25) * widthFactor
            c.velocity = 95
            c.velocityRange = 30
            c.emissionLongitude = up ? .pi / 2 : -.pi / 2
            c.emissionRange = .pi / 10
            c.scale = 0.16
            c.scaleRange = 0.05
            c.spinRange = 1.2
            c.alphaRange = 0.2
            c.lifetime = Float((h + 60) / 65)
            cells.append(c)
        }
        layer.emitterCells = cells
        if gusting { gusting = false; addGusts() }
    }

    func reconfigure() { configure(size: size, wind: Prefs.wind) }

    /// Ráfagas suaves: la aceleración lateral oscila. Lo anima el servidor de
    /// ventanas; la app no hace nada por fotograma.
    private func addGusts() {
        guard !gusting else { return }
        gusting = true
        let wind = Prefs.wind
        for (i, d) in depths.enumerated() {
            let base = windAccel(d, wind)
            let k = d.speed / 52
            let a = CAKeyframeAnimation(keyPath: "emitterCells.\(d.name).xAcceleration")
            a.values = [base, base + 9 * k, base - 7 * k, base + 4 * k, base - 3 * k, base]
            a.keyTimes = [0, 0.2, 0.45, 0.65, 0.85, 1]
            a.calculationMode = .cubic
            a.duration = 19 + Double(i) * 4.3
            a.repeatCount = .infinity
            layer.add(a, forKey: "gust-\(d.name)")
        }
    }

    private func removeGusts() {
        guard gusting else { return }
        gusting = false
        for d in depths { layer.removeAnimation(forKey: "gust-\(d.name)") }
    }

    /// 0 = no nacen copos nuevos: los que hay terminan de caer y la GPU descansa.
    func setRate(_ rate: Float) {
        if layer.birthRate != rate { layer.birthRate = rate }
        if rate > 0 { addGusts() } else { removeGusts() }
    }
}

// MARK: - Ventanas propias

class HostView: NSView {
    /// La capa de la vista. Vista respaldada por capa (no "layer-hosting"): AppKit
    /// crea y coloca la capa, y la nieve va en subcapas suyas.
    var root: CALayer { layer! }
    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layerContentsRedrawPolicy = .never   // AppKit no redibuja nada
        layer!.backgroundColor = .clear
    }
    override var isOpaque: Bool { false }
    required init?(coder: NSCoder) { fatalError("init(coder:) no se usa") }
}

/// Vista que sí recibe clics (el saludo escrito en la nieve) y pone la manita.
/// Como ClickHostView, pero si arrastras mueve su ventana (y avisa al soltar).
final class DragClickView: HostView {
    var onClick: ((CGPoint) -> Void)?
    var onMoved: ((CGPoint) -> Void)?
    private var start: CGPoint = .zero
    private var origin: CGPoint = .zero
    private var moved = false
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseDown(with event: NSEvent) {
        start = NSEvent.mouseLocation
        origin = window?.frame.origin ?? .zero
        moved = false
    }
    override func mouseDragged(with event: NSEvent) {
        let p = NSEvent.mouseLocation
        if !moved && hypot(p.x - start.x, p.y - start.y) < 4 { return }
        if !moved { moved = true; NSCursor.closedHand.set() }
        window?.setFrameOrigin(CGPoint(x: origin.x + p.x - start.x, y: origin.y + p.y - start.y))
    }
    override func mouseUp(with event: NSEvent) {
        if moved {
            NSCursor.pointingHand.set()
            if let o = window?.frame.origin { onMoved?(o) }
        } else {
            onClick?(convert(event.locationInWindow, from: nil))
        }
    }
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach { removeTrackingArea($0) }
        addTrackingArea(NSTrackingArea(rect: bounds, options: [.cursorUpdate, .activeAlways, .inVisibleRect],
                                       owner: self, userInfo: nil))
    }
    override func cursorUpdate(with event: NSEvent) { NSCursor.pointingHand.set() }
}

final class ClickHostView: HostView {
    var onClick: ((CGPoint) -> Void)?

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseDown(with event: NSEvent) {
        onClick?(convert(event.locationInWindow, from: nil))
    }
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach { removeTrackingArea($0) }
        addTrackingArea(NSTrackingArea(rect: bounds, options: [.cursorUpdate, .activeAlways, .inVisibleRect],
                                       owner: self, userInfo: nil))
    }
    override func cursorUpdate(with event: NSEvent) { NSCursor.pointingHand.set() }
}

/// Qué espacio (escritorio normal o app a pantalla completa) enseña cada pantalla.
/// Usa CGSCopyManagedDisplaySpaces, la función que macOS usa para Mission Control.
/// No es pública, así que se busca en tiempo de ejecución: si algún día falta, devuelve nil
/// y Copito vuelve a mirar el tamaño de las ventanas.
enum SpaceInfo {
    private typealias MainConnection = @convention(c) () -> Int32
    private typealias CopySpaces = @convention(c) (Int32) -> Unmanaged<CFArray>?
    private static let handle = dlopen(nil, RTLD_NOW)
    private static let mainConnection: MainConnection? = {
        guard let sym = dlsym(handle, "CGSMainConnectionID") else { return nil }
        return unsafeBitCast(sym, to: MainConnection.self)
    }()
    private static let copySpaces: CopySpaces? = {
        guard let sym = dlsym(handle, "CGSCopyManagedDisplaySpaces") else { return nil }
        return unsafeBitCast(sym, to: CopySpaces.self)
    }()

    /// Para el registro: tipo del espacio actual en cada pantalla ("Main:0", "1A2B…:4").
    static var summary: String {
        guard let conn = mainConnection, let copy = copySpaces else { return "sin CGS" }
        guard let displays = copy(conn())?.takeRetainedValue() as? [[String: Any]] else { return "CGS vacío" }
        return displays.map { d in
            let id = (d["Display Identifier"] as? String ?? "?").prefix(8)
            let type = (d["Current Space"] as? [String: Any])?["type"].map { "\($0)" } ?? "?"
            return "\(id):\(type)"
        }.joined(separator: " ")
    }

    static func fullscreenDisplays() -> Set<CGDirectDisplayID>? {
        guard let conn = mainConnection, let copy = copySpaces,
              let displays = copy(conn())?.takeRetainedValue() as? [[String: Any]] else { return nil }
        var result: Set<CGDirectDisplayID> = []
        for d in displays {
            guard let current = d["Current Space"] as? [String: Any],
                  (current["type"] as? NSNumber)?.intValue == 4 else { continue }
            let id = d["Display Identifier"] as? String ?? ""
            for screen in NSScreen.screens where id == "Main" || id == screen.uuidString {
                result.insert(screen.displayID)
            }
        }
        return result
    }
}

extension NSScreen {
    var displayID: CGDirectDisplayID {
        (deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value ?? 0
    }
    var uuidString: String {
        guard let uuid = CGDisplayCreateUUIDFromDisplayID(displayID)?.takeRetainedValue() else { return "" }
        return (CFUUIDCreateString(nil, uuid) as String?) ?? ""
    }
}

final class OverlayWindow: NSWindow {
    let host: HostView

    init(frame: CGRect, level: NSWindow.Level, host: HostView? = nil) {
        self.host = host ?? HostView(frame: NSRect(origin: .zero, size: frame.size))
        super.init(contentRect: frame, styleMask: .borderless, backing: .buffered, defer: false)
        setFrame(frame, display: false)
        contentView = self.host   // ojo: "host" a secas sería el parámetro, que puede venir vacío
        self.level = level
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        ignoresMouseEvents = true          // los clics atraviesan la nieve
        isReleasedWhenClosed = false
        animationBehavior = .none
        // Sin .fullScreenAuxiliary: no aparece sobre apps a pantalla completa.
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
    }
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

/// Encima del fondo de pantalla y debajo de los iconos del escritorio.
let groundLevel = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) - 1)

/// Por cada pantalla: una ventana a ras de fondo de pantalla (la nota, y la
/// nieve si va "detrás") y otra justo por encima de las ventanas normales (los
/// montoncitos, y la nieve si va "por todas partes").
final class ScreenRig {
    let screen: NSScreen
    let frame: CGRect
    let ground: OverlayWindow
    let top: OverlayWindow
    /// Por encima del Dock: la tira de nieve del borde inferior, la nieve del Dock y la quitanieves.
    let front: OverlayWindow
    let field: SnowField
    let caps = CALayer()

    init(screen: NSScreen) {
        self.screen = screen
        frame = screen.frame
        ground = OverlayWindow(frame: frame, level: groundLevel)
        top = OverlayWindow(frame: frame, level: NSWindow.Level(rawValue: NSWindow.Level.normal.rawValue + 1))
        front = OverlayWindow(frame: frame, level: NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.dockWindow)) + 1))
        field = SnowField(size: frame.size)
        caps.frame = CGRect(origin: .zero, size: frame.size)
        top.host.root.addSublayer(caps)
        placeField()
    }

    var fieldWindow: OverlayWindow { Prefs.placement == .behind ? ground : top }

    func placeField() {
        field.layer.removeFromSuperlayer()
        if Prefs.placement == .behind {
            ground.host.root.addSublayer(field.layer)
        } else {
            top.host.root.insertSublayer(field.layer, below: caps)
        }
    }

    func show() { ground.orderFrontRegardless(); top.orderFrontRegardless(); front.orderFrontRegardless() }
    func hide() { ground.orderOut(nil); top.orderOut(nil); front.orderOut(nil) }

    /// Punto global (coordenadas de Cocoa) a coordenadas de esta pantalla.
    func local(_ p: CGPoint) -> CGPoint { CGPoint(x: p.x - frame.minX, y: p.y - frame.minY) }
}

// MARK: - Montoncitos sobre las ventanas

struct SeenWindow {
    let id: CGWindowID
    let rect: CGRect       // coordenadas globales de Cocoa (origen abajo a la izquierda)
    var isWidget = false
}

/// Lee las ventanas normales en pantalla, de delante hacia atrás. Solo usa la
/// posición y el tamaño, que macOS da sin pedir permiso de grabación.
func visibleWindows() -> [SeenWindow] {
    guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]],
          let primary = NSScreen.screens.first
    else { return [] }
    let myPid = Int(ProcessInfo.processInfo.processIdentifier)
    let primaryH = primary.frame.height
    var out: [SeenWindow] = []
    var widgets: [SeenWindow] = []
    for w in list {
        // Widgets del escritorio: van por debajo de todas las ventanas.
        let owner = w[kCGWindowOwnerName as String] as? String ?? ""
        if (w[kCGWindowLayer as String] as? Int ?? 0) < 0,
           owner.contains("Notification") || owner.contains("Widget"),
           let num = w[kCGWindowNumber as String] as? Int,
           let bd = w[kCGWindowBounds as String] as? NSDictionary,
           let cg = CGRect(dictionaryRepresentation: bd as CFDictionary),
           ((w[kCGWindowAlpha as String] as? Double) ?? 1) > 0.3,
           (60...1000).contains(cg.width), (60...1000).contains(cg.height) {
            // La ventana del widget trae un margen transparente alrededor de la tarjeta.
            let rect = CGRect(x: cg.minX, y: primaryH - cg.maxY, width: cg.width, height: cg.height).insetBy(dx: 9, dy: 9)
            widgets.append(SeenWindow(id: CGWindowID(num), rect: rect, isWidget: true))
            continue
        }
        guard (w[kCGWindowLayer as String] as? Int) == 0,
              (w[kCGWindowOwnerPID as String] as? Int) != myPid,
              let num = w[kCGWindowNumber as String] as? Int,
              let bd = w[kCGWindowBounds as String] as? NSDictionary,
              let cg = CGRect(dictionaryRepresentation: bd as CFDictionary)
        else { continue }
        let alpha = (w[kCGWindowAlpha as String] as? Double) ?? 1
        guard alpha > 0.05, cg.width >= 160, cg.height >= 80 else { continue }
        // CoreGraphics: origen arriba a la izquierda. Cocoa: abajo a la izquierda.
        let rect = CGRect(x: cg.minX, y: primaryH - cg.maxY, width: cg.width, height: cg.height)
        out.append(SeenWindow(id: CGWindowID(num), rect: rect))
    }
    return out + widgets
}

/// Radio de las esquinas de las ventanas: macOS 26 las redondea mucho más.
let windowCornerRadius: CGFloat = ProcessInfo.processInfo.operatingSystemVersion.majorVersion >= 26 ? 24 : 10

final class Pile {
    let id: CGWindowID
    var rect: CGRect
    var amount: CGFloat = 0                 // 0…1 de la altura máxima
    let seed = CGFloat.random(in: 0...100)
    var dents: [(x: CGFloat, depth: CGFloat)] = []   // huellas del cursor
    var segments: [ClosedRange<CGFloat>] = []        // tramos visibles del borde (x global)
    var layer: CAShapeLayer?
    weak var rig: ScreenRig?
    var drawnAmount: CGFloat = -1
    var dirty = true
    var missingSince: CFTimeInterval?
    /// -1…1: hacia qué lado se ha cargado la nieve al arrastrar la ventana (+ = derecha).
    var lean: CGFloat = 0
    var drawnLean: CGFloat = 0
    /// Fracciones de nieve que aún no llegaban a un trozo entero; se acumulan.
    var pendingChunks: CGFloat = 0
    /// 0…1: carámbanos colgando del borde (crecen con la nieve quieta mucho rato).
    var ice: CGFloat = 0
    var drawnIce: CGFloat = 0
    /// Carámbanos rotos con el ratón (índice → cuándo), vuelven a crecer en minuto y medio.
    var brokenIce: [Int: CFTimeInterval] = [:]
    /// Tramos visibles del borde de abajo (de ahí cuelgan los carámbanos).
    var bottomSegments: [ClosedRange<CGFloat>] = []
    var iceLayer: CAGradientLayer?
    var iceShine: CAShapeLayer?
    func removeIce() {
        iceLayer?.removeFromSuperlayer(); iceLayer = nil
        iceShine?.removeFromSuperlayer(); iceShine = nil
    }

    /// Carámbanos de esta ventana: posición (relativa a su borde izquierdo), largo y ancho.
    /// Cuelgan del borde de abajo, en racimos: alguno largo entre varios cortos.
    func icicles(now: CFTimeInterval) -> [(k: Int, xl: CGFloat, len: CGFloat, width: CGFloat)] {
        guard ice > 0.04 else { return [] }
        let r = windowCornerRadius
        var out: [(Int, CGFloat, CGFloat, CGFloat)] = []
        var k = 0
        var xl = r + 8
        while xl < rect.width - r - 6 {
            let v = sin(CGFloat(k) * 12.9898 + seed * 78.233) * 43758.5453
            let hsh = v - floor(v)
            let step = 7 + 16 * hsh
            let x = rect.minX + xl
            if hsh > 0.18, bottomSegments.contains(where: { $0.contains(x) }) {
                var grown: CGFloat = 1
                if let t = brokenIce[k] { grown = min(1, CGFloat(now - t) / 90) }
                let long = hsh > 0.72
                let base: CGFloat = long ? 14 + 18 * (hsh - 0.72) / 0.28 : 3 + 8 * hsh
                let len = base * ice * min(1, amount * 1.6 + 0.3) * grown
                if len > 1.5 { out.append((k, xl, len, (long ? 4.4 : 2.8) + 1.8 * hsh)) }
            }
            k += 1
            xl += step
        }
        return out
    }

    init(id: CGWindowID, rect: CGRect) { self.id = id; self.rect = rect }

    var visibleWidth: CGFloat { segments.reduce(0) { $0 + ($1.upperBound - $1.lowerBound) } }

    /// Cuánto baja el borde de la ventana en las esquinas redondeadas, respecto a su
    /// parte de arriba: 0 en el tramo recto y hasta el radio en el extremo.
    func cornerDrop(at x: CGFloat) -> CGFloat {
        let r = windowCornerRadius
        let d = min(x, rect.width - x)
        guard d < r else { return 0 }
        let k = r - max(0, d)
        return r - sqrt(max(0, r * r - k * k))
    }

    /// Altura del montón en una x relativa a la ventana.
    func height(at x: CGFloat, maxH: CGFloat) -> CGFloat {
        let w = rect.width
        var n = 0.62 + 0.2 * sin(x / 37 + seed) + 0.1 * sin(x / 13 + seed * 2.3) + 0.06 * sin(x / 5.3 + seed * 4.1)
        n = max(0.25, n)
        // En la curva de la esquina la nieve se va afinando y desaparece donde el borde
        // ya es casi vertical: ahí no se sostendría.
        let r = windowCornerRadius
        let taper = smoothstep(r * 0.25, r * 1.5, min(x, w - x))
        var dent: CGFloat = 0
        for d in dents {
            let k = exp(-pow((x - d.x) / 18, 2))
            dent = max(dent, k * d.depth)
        }
        // Al arrastrar, la nieve se queda atrás por inercia y se amontona en ese lado.
        let u = x / max(w, 1) - 0.5
        let tilt = max(0.12, 1 + lean * u * 1.8)
        return maxH * amount * n * taper * tilt * (1 - 0.92 * dent)
    }
}

final class PileManager {
    private var piles: [CGWindowID: Pile] = [:]
    /// Las ventanas de la última vuelta, de delante hacia atrás.
    private(set) var lastWindows: [SeenWindow] = []
    private var lastTick = CACurrentMediaTime()
    private var lastPuff: CFTimeInterval = 0
    var rigs: [ScreenRig] = []

    var hasSnow: Bool { piles.values.contains { $0.amount > 0.001 } }
    /// Para el deshielo de Reyes: la nieve se derrite mucho más rápido.
    var meltBoost: CGFloat = 1

    func rig(containing p: CGPoint) -> ScreenRig? {
        rigs.first { $0.frame.contains(p) }
    }

    /// Una vuelta: leer ventanas, detectar movimientos, crecer o derretir y redibujar.
    func tick(snowing: Bool, rate: Float) {
        let now = CACurrentMediaTime()
        let dt = CGFloat(min(1.0, now - lastTick))
        lastTick = now
        let maxH = Prefs.intensity.maxPile
        let windows = visibleWindows()
        lastWindows = windows
        var present = Set<CGWindowID>()

        var front: [CGRect] = []
        for w in windows {
            present.insert(w.id)
            let pile: Pile
            if let p = piles[w.id] {
                pile = p
                if moved(p.rect, w.rect) {
                    if p.missingSince != nil {
                        // Volvió de otro escritorio en otro sitio: sin animación.
                        p.amount = 0; p.dents = []; p.lean = 0
                    } else {
                        handleMove(p, from: p.rect, to: w.rect, dt: dt)
                    }
                    p.rect = w.rect
                    p.dirty = true
                }
                if p.missingSince != nil { p.missingSince = nil; p.dirty = true }
            } else {
                pile = Pile(id: w.id, rect: w.rect)
                piles[w.id] = pile
            }
            // Tramos visibles del borde superior: lo que no tapa ninguna ventana de delante.
            let bandLow = w.rect.maxY - 3, bandHigh = w.rect.maxY + maxH + 2
            var segs: [ClosedRange<CGFloat>] = [w.rect.minX...w.rect.maxX]
            for f in front where f.minY < bandHigh && f.maxY > bandLow {
                segs = subtract(segs, f.minX...f.maxX)
            }
            segs = segs.filter { $0.upperBound - $0.lowerBound > 6 }
            if segs != pile.segments { pile.segments = segs; pile.dirty = true }
            var bsegs: [ClosedRange<CGFloat>] = [w.rect.minX...w.rect.maxX]
            for f in front where f.minY < w.rect.minY + 2 && f.maxY > w.rect.minY - 34 {
                bsegs = subtract(bsegs, f.minX...f.maxX)
            }
            bsegs = bsegs.filter { $0.upperBound - $0.lowerBound > 6 }
            if bsegs != pile.bottomSegments { pile.bottomSegments = bsegs; pile.dirty = true }
            let r = rig(containing: CGPoint(x: w.rect.midX, y: w.rect.maxY - 1))
            if r !== pile.rig {
                pile.layer?.removeFromSuperlayer(); pile.layer = nil
                pile.removeIce()
                pile.rig = r
                pile.dirty = true
            }
            front.append(w.rect)
        }

        // Ventanas que ya no se ven. Si desaparece una sola (cerrada, minimizada), su
        // nieve se queda en el aire y cae donde estaba. Si desaparecen varias de golpe
        // (cambio de escritorio, ocultar la app), se esconde sin animación y se guarda
        // un rato por si vuelven.
        let vanished = piles.values.filter { !present.contains($0.id) && $0.missingSince == nil }
        let animate = vanished.count == 1
        for p in vanished {
            p.missingSince = now
            if animate && p.amount > 0.05 {
                let closed = !windowExists(p.id)
                shakeOff(p)
                if closed { piles[p.id] = nil }
            } else {
                p.layer?.removeFromSuperlayer(); p.layer = nil
                p.removeIce()
            }
        }
        for (id, p) in piles {
            if let since = p.missingSince, now - since > 600 { p.removeIce(); piles[id] = nil }
        }

        // Crecer mientras nieva; derretirse despacio si no.
        let growth: CGFloat = snowing ? CGFloat(rate) / 180 : -meltBoost / 240
        let mouse = NSEvent.mouseLocation
        for p in piles.values where p.missingSince == nil {
            let old = p.amount
            p.amount = min(1, max(0, p.amount + growth * dt))
            if abs(p.amount - p.drawnAmount) > 0.012 || (p.amount == 0 && old > 0) { p.dirty = true }
            // La nieve nueva va igualando el montón poco a poco.
            if p.lean != 0 {
                p.lean *= max(0, 1 - dt * (snowing ? 0.04 : 0.01))
                if abs(p.lean) < 0.01 { p.lean = 0 }
                if abs(p.lean - p.drawnLean) > 0.03 { p.dirty = true }
            }
            if !p.dents.isEmpty {
                for i in p.dents.indices { p.dents[i].depth -= dt / 25 }   // la huella se rellena
                p.dents.removeAll { $0.depth <= 0 }
                p.dirty = true
            }
            if !Prefs.icicles { p.ice = 0 }
            else if snowing && p.amount > 0.25 { p.ice = min(1, p.ice + dt / 90) }
            else if !snowing { p.ice = max(0, p.ice - dt * meltBoost / 900) }
            if abs(p.ice - p.drawnIce) > 0.04 || (p.ice == 0 && p.drawnIce > 0) { p.dirty = true }
            if !p.brokenIce.isEmpty {
                p.brokenIce = p.brokenIce.filter { now - $0.value < 90 }
                p.dirty = true
            }
            touchIcicles(p, mouse: mouse, now: now)
            poke(p, mouse: mouse, maxH: maxH, now: now)
            if p.dirty { draw(p, maxH: maxH); drawIce(p) }
        }
    }

    /// ¿Sigue existiendo la ventana aunque no se vea (minimizada, en otro escritorio)?
    func windowExists(_ id: CGWindowID) -> Bool {
        let info = CGWindowListCopyWindowInfo([.optionIncludingWindow], id) as? [[String: Any]]
        return !(info ?? []).isEmpty
    }

    private func moved(_ a: CGRect, _ b: CGRect) -> Bool {
        abs(a.minX - b.minX) > 1.5 || abs(a.maxY - b.maxY) > 1.5 || abs(a.width - b.width) > 1.5
    }

    private func subtract(_ segs: [ClosedRange<CGFloat>], _ cut: ClosedRange<CGFloat>) -> [ClosedRange<CGFloat>] {
        var out: [ClosedRange<CGFloat>] = []
        for s in segs {
            if cut.upperBound <= s.lowerBound || cut.lowerBound >= s.upperBound { out.append(s); continue }
            if cut.lowerBound > s.lowerBound { out.append(s.lowerBound...cut.lowerBound) }
            if cut.upperBound < s.upperBound { out.append(cut.upperBound...s.upperBound) }
        }
        return out
    }

    /// El cursor aparta la nieve por donde pasa.
    /// Desde el movimiento del ratón (más rápido que el tick).
    func touchIcicles(at mouse: CGPoint) {
        let now = CACurrentMediaTime()
        for p in piles.values { touchIcicles(p, mouse: mouse, now: now) }
    }

    /// El ratón toca un carámbano: se parte, cae y suena la siguiente nota de Jingle Bells.
    private func touchIcicles(_ p: Pile, mouse: CGPoint, now: CFTimeInterval) {
        guard p.ice > 0.15, let rig = p.rig,
              mouse.y <= p.rect.minY + 1, mouse.y >= p.rect.minY - 34,
              mouse.x > p.rect.minX, mouse.x < p.rect.maxX else { return }
        for c in p.icicles(now: now) where c.len > 4 {
            let x = p.rect.minX + c.xl
            guard abs(mouse.x - x) < c.width / 2 + 3, mouse.y >= p.rect.minY - c.len - 2 else { continue }
            p.brokenIce[c.k] = now
            drawIce(p)
            dropIcicle(in: rig, at: rig.local(CGPoint(x: x, y: p.rect.minY - c.len / 2)), length: c.len, width: c.width)
            return
        }
    }

    private func dropIcicle(in rig: ScreenRig, at p: CGPoint, length: CGFloat, width: CGFloat) {
        let shard = CAShapeLayer()
        let path = CGMutablePath()
        addIcicle(path, x: 0, y: length / 2, length: length, width: width, seed: CGFloat.random(in: 0...3))
        shard.path = path
        shard.fillColor = CGColor(red: 0.86, green: 0.94, blue: 1, alpha: 0.85)
        shard.strokeColor = CGColor(red: 1, green: 1, blue: 1, alpha: 0.7)
        shard.lineWidth = 0.5
        shard.position = p
        rig.top.host.root.addSublayer(shard)
        let floor: CGFloat = 8
        let t = CFTimeInterval(sqrt(2 * max(p.y - floor, 1) / 1400))
        let pan = Sounds.pan(x: p.x, width: rig.frame.width)
        Sounds.shared.play("tink", volume: 0.25, pan: pan)
        CATransaction.begin()
        CATransaction.setCompletionBlock {
            shard.removeFromSuperlayer()
            JingleBells.play(volume: 0.55, pan: pan)
        }
        let drop = CABasicAnimation(keyPath: "position.y")
        drop.fromValue = p.y
        drop.toValue = floor
        drop.duration = t
        drop.timingFunction = CAMediaTimingFunction(controlPoints: 0.5, 0, 1, 1)
        let spin = CABasicAnimation(keyPath: "transform.rotation.z")
        spin.toValue = CGFloat.random(in: -1.2...1.2)
        spin.duration = t
        shard.position.y = floor
        shard.add(drop, forKey: "drop")
        shard.add(spin, forKey: "spin")
        CATransaction.commit()
    }

    private func poke(_ p: Pile, mouse: CGPoint, maxH: CGFloat, now: CFTimeInterval) {
        guard p.amount > 0.15,
              mouse.y >= p.rect.maxY - 2, mouse.y <= p.rect.maxY + maxH * p.amount + 4,
              p.segments.contains(where: { $0.contains(mouse.x) })
        else { return }
        let x = mouse.x - p.rect.minX
        if let i = p.dents.firstIndex(where: { abs($0.x - x) < 10 }) {
            if p.dents[i].depth > 0.6 { return }
            p.dents[i].depth = 1
        } else {
            p.dents.append((x: x, depth: 1))
        }
        p.dirty = true
        if now - lastPuff > 0.08, let rig = p.rig {
            lastPuff = now
            puff(in: rig, at: rig.local(CGPoint(x: mouse.x, y: p.rect.maxY + maxH * p.amount * 0.6)), count: 5)
        }
    }

    private func draw(_ p: Pile, maxH: CGFloat) {
        p.dirty = false
        p.drawnAmount = p.amount
        p.drawnLean = p.lean
        guard let rig = p.rig, p.amount > 0.02, !p.segments.isEmpty, p.rect.maxY < rig.frame.maxY - 2 else {
            p.layer?.removeFromSuperlayer(); p.layer = nil
            return
        }
        let ox = rig.frame.minX
        let top = p.rect.maxY - rig.frame.minY
        let path = CGMutablePath()
        for s in p.segments {
            // La nieve se apoya en el borde real de la ventana, que en las esquinas baja
            // siguiendo la curva. Por debajo solapa un poco la barra de título, menos
            // donde el montón es fino, para que no quede una raya blanca suelta.
            var upper: [CGPoint] = []
            var lower: [CGPoint] = []
            var x = s.lowerBound
            while true {
                let xl = x - p.rect.minX
                let surface = top - p.cornerDrop(at: xl)
                let h = p.height(at: xl, maxH: maxH)
                upper.append(CGPoint(x: x - ox, y: surface + h))
                lower.append(CGPoint(x: x - ox, y: surface - min(2.5, h)))
                if x >= s.upperBound { break }
                x = min(s.upperBound, x + 2)
            }
            guard let first = lower.first else { continue }
            path.move(to: first)
            path.addLines(between: [first] + upper)
            path.addLines(between: [upper.last!] + lower.reversed())
            path.closeSubpath()
        }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        let shape: CAShapeLayer
        if let existing = p.layer {
            shape = existing
        } else {
            shape = CAShapeLayer()
            shape.fillColor = snowWhite
            shape.strokeColor = nil          // un contorno marcaría también la base sobre la barra de título
            shape.shadowColor = snowShadow
            shape.shadowOpacity = 0.28
            shape.shadowRadius = 2
            shape.shadowOffset = CGSize(width: 0, height: -1)
            shape.contentsScale = rig.screen.backingScaleFactor
            rig.caps.addSublayer(shape)
            p.layer = shape
        }
        shape.path = path
        shape.shadowPath = path
        CATransaction.commit()
    }

    /// Carámbanos bajo el borde de abajo de la ventana: hielo translúcido con degradado
    /// (más blanco arriba, más transparente en la punta), un cordón de hielo pegado al
    /// borde y un brillo fino en cada uno.
    private func drawIce(_ p: Pile) {
        p.drawnIce = p.ice
        guard Prefs.icicles, let rig = p.rig, p.missingSince == nil else { p.removeIce(); return }
        let list = p.icicles(now: CACurrentMediaTime())
        guard !list.isEmpty else { p.removeIce(); return }
        let maxLen = list.map { $0.len }.max() ?? 0
        let ox = rig.frame.minX, oy = rig.frame.minY
        let box = CGRect(x: p.rect.minX - ox - 4, y: p.rect.minY - oy - maxLen - 2,
                         width: p.rect.width + 8, height: maxLen + 6)
        let topY = box.height - 4          // borde de abajo de la ventana, dentro de la caja
        let shape = CGMutablePath(), shine = CGMutablePath()
        for c in list {
            let x = c.xl + 4
            let sd = CGFloat(c.k) * 0.37
            addIcicle(shape, x: x, y: topY + 1.2, length: c.len, width: c.width, seed: sd)
            if c.len > 6 { addIcicleShine(shine, x: x, y: topY, length: c.len, width: c.width, seed: sd) }
        }
        // Cordón de hielo a lo largo del borde, solo donde se ve.
        for sgm in p.bottomSegments {
            let a = max(sgm.lowerBound, p.rect.minX + windowCornerRadius) - p.rect.minX + 4
            let b = min(sgm.upperBound, p.rect.maxX - windowCornerRadius) - p.rect.minX + 4
            // Mismo sentido de giro que los carámbanos, para que no se "resten" al rellenar.
            if b - a > 4 {
                shape.move(to: CGPoint(x: a, y: topY + 2))
                shape.addLine(to: CGPoint(x: a, y: topY - 0.6))
                shape.addLine(to: CGPoint(x: b, y: topY - 0.6))
                shape.addLine(to: CGPoint(x: b, y: topY + 2))
                shape.closeSubpath()
            }
        }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        let g: CAGradientLayer
        if let l = p.iceLayer { g = l } else {
            g = CAGradientLayer()
            g.colors = [CGColor(red: 0.96, green: 0.99, blue: 1, alpha: 0.97),
                        CGColor(red: 0.80, green: 0.91, blue: 1, alpha: 0.85),
                        CGColor(red: 0.66, green: 0.84, blue: 1, alpha: 0.45)]
            g.locations = [0, 0.45, 1]
            g.startPoint = CGPoint(x: 0.5, y: 1)
            g.endPoint = CGPoint(x: 0.5, y: 0)
            g.shadowColor = CGColor(red: 0.15, green: 0.35, blue: 0.65, alpha: 1)
            g.shadowOpacity = 0.35
            g.shadowRadius = 1.2
            g.shadowOffset = CGSize(width: 0, height: -0.5)
            let m = CAShapeLayer()
            g.mask = m
            rig.caps.addSublayer(g)
            p.iceLayer = g
            let sh = CAShapeLayer()
            sh.fillColor = nil
            sh.strokeColor = CGColor(red: 1, green: 1, blue: 1, alpha: 0.85)
            sh.lineWidth = 0.7
            sh.lineCap = .round
            rig.caps.addSublayer(sh)
            p.iceShine = sh
        }
        g.frame = box
        (g.mask as? CAShapeLayer)?.frame = g.bounds
        (g.mask as? CAShapeLayer)?.path = shape
        g.shadowPath = shape
        p.iceShine?.frame = box
        p.iceShine?.path = shine
        CATransaction.commit()
    }

    // MARK: Movimiento

    private var liveChunks = 0
    private let maxChunks = 160

    /// La ventana se ha movido desde la vuelta anterior.
    private func handleMove(_ p: Pile, from old: CGRect, to new: CGRect, dt: CGFloat) {
        let dx = new.minX - old.minX
        let dy = new.maxY - old.maxY
        // Los carámbanos no aguantan el meneo: se rompen y saltan.
        if p.ice > 0.15, let rig = p.rig {
            var shards: [(CGPoint, CGVector)] = []
            var x = old.minX + windowCornerRadius + 14
            while x < old.maxX - windowCornerRadius - 10 && shards.count < 24 {
                shards.append((rig.local(CGPoint(x: x, y: old.minY - 4)),
                               CGVector(dx: CGFloat.random(in: -60...60) - dx * 0.3, dy: CGFloat.random(in: 20...120))))
                x += 34
            }
            flingChunks(shards, in: rig, size: 1.2...2.6, color: iceColor)
            for k in 0..<3 { JingleBells.play(volume: 0.45, delay: Double(k) * 0.16) }
        }
        p.ice = 0
        // Un salto grande de golpe (maximizar, mosaico, cambiar de pantalla): la nieve
        // se queda en el aire donde estaba y cae.
        if hypot(dx, dy) > 350 {
            shakeOff(p, push: CGVector(dx: -dx * 0.6, dy: 0))
            return
        }
        // Solo cambia el ancho: lo que queda fuera del nuevo borde se cae.
        if abs(dy) < 1.5 && (abs(dx) < 1.5 || abs(new.maxX - old.maxX) < 1.5) {
            resizeShed(p, from: old, to: new)
            return
        }
        drag(p, from: old, to: new, dt: dt)
    }

    /// Arrastre: la nieve aguanta encima, se carga hacia atrás por inercia y se va
    /// desprendiendo por el borde de atrás; cuanto más rápido, más cae.
    private func drag(_ p: Pile, from old: CGRect, to new: CGRect, dt: CGFloat) {
        let step = max(dt, 1.0 / 60)
        let v = CGVector(dx: (new.minX - old.minX) / step, dy: (new.maxY - old.maxY) / step)
        let speed = hypot(v.dx, v.dy)

        // Inercia: si la ventana va a la derecha, la nieve se queda atrás (a la izquierda).
        let target = max(-1, min(1, -v.dx / 900))
        p.lean += (target - p.lean) * min(1, step * 6)

        guard p.amount > 0.03 else { return }
        var loss = max(0, speed - 110) / 3200 * step * 5
        if v.dy < -150 { loss += (-v.dy - 150) / 2600 * step * 5 }   // bajar deprisa la levanta
        if v.dy > 150 { loss *= 0.5 }                                  // subir la aprieta
        loss = min(0.6, loss)
        guard loss > 0 else { return }

        let lost = p.amount * loss
        p.amount -= lost
        guard let rig = p.rig else { return }

        // Trozos: proporcionales a la nieve perdida y al ancho de la ventana.
        p.pendingChunks += lost * new.width / 20
        let n = min(8, Int(p.pendingChunks))
        p.pendingChunks -= CGFloat(n)
        guard n > 0 else { return }

        let maxH = Prefs.intensity.maxPile
        let horizontal = abs(v.dx) > abs(v.dy) * 0.6
        var spawned: [(CGPoint, CGVector)] = []
        for _ in 0..<n {
            let x: CGFloat
            if horizontal {
                // Por el borde de atrás, donde se ha amontonado.
                let w = new.width * 0.28
                x = v.dx > 0 ? new.minX + CGFloat.random(in: 0...w) : new.maxX - CGFloat.random(in: 0...w)
            } else {
                x = CGFloat.random(in: (new.minX + 10)...(new.maxX - 10))
            }
            let h = max(4, p.height(at: x - new.minX, maxH: maxH))
            let start = rig.local(CGPoint(x: x, y: new.maxY + h * 0.6))
            // Llevaban la velocidad de la ventana, pero se quedan atrás.
            var vx = v.dx * 0.5 + CGFloat.random(in: -35...35)
            if horizontal { vx += v.dx > 0 ? -50 : 50 }
            let vy = v.dy * 0.35 + CGFloat.random(in: 10...90)
            spawned.append((start, CGVector(dx: vx, dy: vy)))
        }
        flingChunks(spawned, in: rig, size: 4...(7 + 8 * p.amount))
        if let first = spawned.first { puff(in: rig, at: first.0, count: 3) }
    }

    /// Redimensionar por un lado: la nieve que se queda sin ventana debajo cae.
    private func resizeShed(_ p: Pile, from old: CGRect, to new: CGRect) {
        guard p.amount > 0.05, let rig = p.rig else { return }
        let maxH = Prefs.intensity.maxPile
        var lostRanges: [ClosedRange<CGFloat>] = []
        if new.maxX < old.maxX - 2 { lostRanges.append(new.maxX...old.maxX) }
        if new.minX > old.minX + 2 { lostRanges.append(old.minX...new.minX) }
        var spawned: [(CGPoint, CGVector)] = []
        for r in lostRanges {
            let n = min(10, max(1, Int((r.upperBound - r.lowerBound) / 18 * p.amount)))
            for _ in 0..<n {
                let x = CGFloat.random(in: r)
                let h = max(4, p.height(at: x - old.minX, maxH: maxH))
                spawned.append((rig.local(CGPoint(x: x, y: old.maxY + h * 0.5)),
                                CGVector(dx: CGFloat.random(in: -25...25), dy: CGFloat.random(in: 0...40))))
            }
        }
        flingChunks(spawned, in: rig, size: 4...(6 + 7 * p.amount))
    }

    /// La nieve se cae entera donde estaba (salto de ventana, sacudir, dejar de cuajar).
    func shakeOff(_ p: Pile, push: CGVector = .zero) {
        defer { p.amount = 0; p.dents = []; p.lean = 0; p.drawnAmount = -1; p.ice = 0; p.removeIce() }
        guard let cap = p.layer, let rig = p.rig else { return }
        if p.amount > 0.15 {
            Sounds.shared.play("shake", volume: Float(0.2 + 0.35 * p.amount),
                               pan: Sounds.pan(x: p.rect.midX - rig.frame.minX, width: rig.frame.width))
        }
        p.layer = nil
        let fade = CABasicAnimation(keyPath: "opacity")
        fade.fromValue = 1
        fade.toValue = 0
        fade.duration = 0.08
        CATransaction.begin()
        CATransaction.setCompletionBlock { cap.removeFromSuperlayer() }
        cap.opacity = 0
        cap.add(fade, forKey: "fade")
        CATransaction.commit()
        guard p.amount > 0.05 else { return }

        let maxH = Prefs.intensity.maxPile
        let n = min(28, max(5, Int(p.visibleWidth / 26 * p.amount)))
        var spawned: [(CGPoint, CGVector)] = []
        for _ in 0..<n {
            guard let seg = p.segments.randomElement() else { break }
            let gx = CGFloat.random(in: seg)
            let h = p.height(at: gx - p.rect.minX, maxH: maxH)
            spawned.append((rig.local(CGPoint(x: gx, y: p.rect.maxY + h * 0.5)),
                            CGVector(dx: push.dx + CGFloat.random(in: -45...45),
                                     dy: push.dy + CGFloat.random(in: 15...110))))
        }
        flingChunks(spawned, in: rig, size: 3...(6 + 8 * p.amount))
    }

    /// Lanza trozos de nieve con física de verdad: velocidad inicial, gravedad y algo
    /// de rozamiento con el aire. Lo anima Core Animation; la app solo calcula la curva.
    func flingChunks(_ items: [(CGPoint, CGVector)], in rig: ScreenRig, size: ClosedRange<CGFloat>, color: CGColor = snowWhite) {
        guard !items.isEmpty else { return }
        let gravity: CGFloat = 1500
        var chunks: [CALayer] = []
        CATransaction.begin()
        CATransaction.setCompletionBlock { [weak self] in
            chunks.forEach { $0.removeFromSuperlayer() }
            self?.liveChunks -= chunks.count
        }
        for (start, v) in items {
            guard liveChunks + chunks.count < maxChunks else { break }
            let s = CGFloat.random(in: size)
            let chunk = CALayer()
            chunk.bounds = CGRect(x: 0, y: 0, width: s * CGFloat.random(in: 1...1.7), height: s)
            chunk.cornerRadius = s / 2
            chunk.backgroundColor = color
            chunk.borderColor = color == snowWhite ? snowEdge : nil
            chunk.borderWidth = color == snowWhite ? 0.5 : 0
            chunk.shadowColor = color == snowWhite ? snowShadow : color
            chunk.shadowOpacity = 0.2
            chunk.shadowRadius = 1.5
            chunk.shadowOffset = CGSize(width: 0, height: -1)
            chunk.position = start
            rig.caps.addSublayer(chunk)
            chunks.append(chunk)

            // Hasta salir por abajo de la pantalla (o 2,4 s como mucho).
            let floorY: CGFloat = -30
            let t = min(2.4, (v.dy + sqrt(v.dy * v.dy + 2 * gravity * max(0, start.y - floorY))) / gravity)
            let steps = 16
            var points: [NSValue] = []
            var end = start
            for i in 0...steps {
                let ti = t * CGFloat(i) / CGFloat(steps)
                let drag = 1 - 0.35 * ti / max(t, 0.01)          // el aire frena lo lateral
                let pt = CGPoint(x: start.x + v.dx * ti * drag, y: start.y + v.dy * ti - gravity * ti * ti / 2)
                points.append(NSValue(point: pt))
                end = pt
            }
            let move = CAKeyframeAnimation(keyPath: "position")
            move.values = points
            move.calculationMode = .cubic
            let spin = CABasicAnimation(keyPath: "transform.rotation.z")
            spin.fromValue = 0
            spin.toValue = (v.dx / 120 + CGFloat.random(in: -2...2)) * t
            let out = CAKeyframeAnimation(keyPath: "opacity")
            out.values = [1, 1, 0]
            out.keyTimes = [0, 0.82, 1]
            let group = CAAnimationGroup()
            group.animations = [move, spin, out]
            group.duration = Double(t)
            chunk.position = end
            chunk.opacity = 0
            chunk.add(group, forKey: "fall")
        }
        liveChunks += chunks.count
        CATransaction.commit()
    }

    /// Una bola ha dado cerca del borde de arriba de la ventana: se le cae la nieve.
    func knock(windowID: CGWindowID, push: CGVector) {
        guard let p = piles[windowID], p.missingSince == nil, p.amount > 0.05 else { return }
        shakeOff(p, push: push)
    }

    /// Un montón con nieve de sobra y un tramo visible largo para que pasee un elfo.
    func elfSpot() -> (pile: Pile, segment: ClosedRange<CGFloat>, rig: ScreenRig)? {
        let options = piles.values.compactMap { p -> (Pile, ClosedRange<CGFloat>, ScreenRig)? in
            guard p.missingSince == nil, p.amount > 0.35, p.layer != nil, let rig = p.rig,
                  let seg = p.segments.max(by: { ($0.upperBound - $0.lowerBound) < ($1.upperBound - $1.lowerBound) }),
                  seg.upperBound - seg.lowerBound > 260 else { return nil }
            return (p, seg, rig)
        }
        guard let pick = options.randomElement() else { return nil }
        return (pick.0, pick.1, pick.2)
    }

    /// Una pisada en la nieve (x global).
    func footprint(_ p: Pile, atX x: CGFloat) {
        p.dents.append((x: x - p.rect.minX, depth: 0.6))
        p.dirty = true
    }

    func shakeAll() {
        for p in piles.values where p.missingSince == nil { shakeOff(p) }
    }

    func clearAll() {
        for p in piles.values { p.layer?.removeFromSuperlayer() }
        piles.removeAll()
    }

    /// Nubecilla de polvo de nieve.
    func puff(in rig: ScreenRig, at p: CGPoint, count: Int) {
        var dots: [CALayer] = []
        CATransaction.begin()
        CATransaction.setCompletionBlock { dots.forEach { $0.removeFromSuperlayer() } }
        for _ in 0..<count {
            let s = CGFloat.random(in: 2...4)
            let d = CALayer()
            d.bounds = CGRect(x: 0, y: 0, width: s, height: s)
            d.cornerRadius = s / 2
            d.backgroundColor = snowWhite
            d.position = p
            rig.caps.addSublayer(d)
            dots.append(d)
            let end = CGPoint(x: p.x + CGFloat.random(in: -22...22), y: p.y + CGFloat.random(in: 4...20))
            let move = CABasicAnimation(keyPath: "position")
            move.fromValue = NSValue(point: p)
            move.toValue = NSValue(point: end)
            move.timingFunction = CAMediaTimingFunction(name: .easeOut)
            let fade = CABasicAnimation(keyPath: "opacity")
            fade.fromValue = 1
            fade.toValue = 0
            let g = CAAnimationGroup()
            g.animations = [move, fade]
            g.duration = 0.55
            d.position = end
            d.opacity = 0
            d.add(g, forKey: "puff")
        }
        CATransaction.commit()
    }
}

// MARK: - Sonidos

/// Sonidos sintetizados (Resources/synth.py). Los efectos cortos suenan una vez;
/// los de los personajes van en bucle y se desplazan de un altavoz a otro según
/// por dónde pase el personaje.
final class Sounds {
    static let shared = Sounds()
    private var playing: [AVAudioPlayer] = []

    private func player(_ name: String) -> AVAudioPlayer? {
        guard Prefs.sounds, let url = Bundle.main.url(forResource: name, withExtension: "m4a"),
              let p = try? AVAudioPlayer(contentsOf: url) else { return nil }
        playing.removeAll { !$0.isPlaying }
        playing.append(p)
        return p
    }

    /// Efecto corto. `pan`: -1 izquierda, 1 derecha.
    func play(_ name: String, volume: Float = 0.6, pan: Float = 0, delay: TimeInterval = 0) {
        guard let p = player(name) else { return }
        p.volume = volume
        p.pan = max(-1, min(1, pan))
        p.prepareToPlay()
        if delay > 0 { p.play(atTime: p.deviceCurrentTime + delay) } else { p.play() }
    }

    /// Sonido en bucle que acompaña a un personaje durante `duration` segundos: entra
    /// y sale con fundido y sigue su posición de izquierda a derecha.
    @discardableResult
    func follow(_ name: String, volume: Float, duration: TimeInterval, pan: @escaping (Double) -> Float) -> AVAudioPlayer? {
        guard let p = player(name) else { return nil }
        p.numberOfLoops = -1
        p.volume = 0
        p.pan = pan(0)
        p.play()
        p.setVolume(volume, fadeDuration: min(1.5, duration / 4))
        let start = CACurrentMediaTime()
        let timer = Timer(timeInterval: 0.1, repeats: true) { t in
            let f = (CACurrentMediaTime() - start) / duration
            p.pan = pan(min(1, f))
            if f >= 0.82 && p.volume >= volume * 0.99 {
                p.setVolume(0, fadeDuration: duration * 0.18)
            }
            if f >= 1 {
                t.invalidate()
                p.stop()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        return p
    }

    /// Posición en pantalla a altavoz: borde izquierdo -1, derecho 1.
    static func pan(x: CGFloat, width: CGFloat) -> Float {
        Float(max(-1, min(1, (x / max(width, 1)) * 2 - 1)))
    }
}

// MARK: - Visitas navideñas

/// Todos los fotogramas de un personaje: nombre_0.png, nombre_1.png, … hasta que falte uno.
func spriteFrames(_ base: String) -> [String] {
    var names: [String] = []
    while Bundle.main.url(forResource: "\(base)_\(names.count)", withExtension: "png") != nil {
        names.append("\(base)_\(names.count)")
    }
    return names
}

func loadSprite(_ name: String) -> CGImage? {
    guard let url = Bundle.main.url(forResource: name, withExtension: "png"),
          let src = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
    return CGImageSourceCreateImageAtIndex(src, 0, nil)
}

/// Papá Noel, los Reyes Magos y los elfos. Cada uno es una capa con dos fotogramas
/// que se alternan y un recorrido que anima Core Animation: la app no hace nada por
/// fotograma.
final class Visitors {
    private var busy = false

    /// Personajes en pantalla a los que se les puede hacer clic para que acaben rápido.
    private var hurries: [(layer: CALayer, rig: ScreenRig, go: () -> Void)] = []

    /// Clic (coordenadas globales): si cae sobre Papá Noel o la quitanieves, ¡a toda prisa!
    @discardableResult
    func hit(_ p: CGPoint) -> Bool {
        for (i, h) in hurries.enumerated() {
            let l = h.rig.local(p)
            let f = (h.layer.presentation() ?? h.layer).frame.insetBy(dx: -12, dy: -12)
            if f.contains(l) {
                hurries.remove(at: i)
                h.go()
                return true
            }
        }
        return false
    }

    private func forgetHurry(_ layer: CALayer) { hurries.removeAll { $0.layer === layer } }

    /// Capa con los fotogramas del personaje alternándose (patas, saludo).
    func sprite(_ names: [String], frameTime: CFTimeInterval = 0.36) -> CALayer? {
        let images = names.compactMap(loadSprite)
        guard let first = images.first else { return nil }
        let l = CALayer()
        l.contents = first
        l.contentsScale = 2
        let k = Prefs.artScale
        l.bounds = CGRect(x: 0, y: 0, width: CGFloat(first.width) / 2 * k, height: CGFloat(first.height) / 2 * k)
        if images.count > 1 {
            let a = CAKeyframeAnimation(keyPath: "contents")
            a.values = images
            a.calculationMode = .discrete
            a.duration = frameTime * Double(images.count)
            // En modo discreto keyTimes lleva un valor más que values (el final, 1).
            a.keyTimes = (0...images.count).map { NSNumber(value: Double($0) / Double(images.count)) }
            a.repeatCount = .infinity
            a.timeOffset = Double.random(in: 0...frameTime)
            l.add(a, forKey: "frames")
        }
        return l
    }

    func move(_ layer: CALayer, through points: [CGPoint], duration: CFTimeInterval, key: String = "position") {
        let a = CAKeyframeAnimation(keyPath: key)
        a.values = points.map { NSValue(point: $0) }
        a.calculationMode = .cubic
        a.duration = duration
        if let last = points.last {
            if key == "position" { layer.position = last } else { (layer as? CAEmitterLayer)?.emitterPosition = last }
        }
        layer.add(a, forKey: key)
    }

    /// Papá Noel cruza el cielo en su trineo, con estela de polvo de estrellas.
    func santa(on rig: ScreenRig) {
        guard !busy, let sleigh = sprite(spriteFrames("santa"), frameTime: 0.09) else { return }
        busy = true
        let root = rig.top.host.root
        let w = rig.frame.width, h = rig.frame.height
        let ltr = Bool.random()
        let dir: CGFloat = ltr ? 1 : -1
        if !ltr { sleigh.transform = CATransform3DMakeScale(-1, 1, 1) }
        let half = sleigh.bounds.width / 2
        let x0 = ltr ? -half - 30 : w + half + 30
        let x1 = ltr ? w + half + 30 : -half - 30
        let baseY = h * CGFloat.random(in: 0.66...0.8)
        let duration: CFTimeInterval = 15

        var path: [CGPoint] = []
        var tail: [CGPoint] = []
        for i in 0...48 {
            let t = CGFloat(i) / 48
            let x = x0 + (x1 - x0) * t
            let y = baseY + sin(t * .pi * 3) * 16 + t * 50      // ondea y va ganando altura
            path.append(CGPoint(x: x, y: y))
            tail.append(CGPoint(x: x - dir * (half - 10), y: y - 16))
        }

        // Estela: estrellitas y polvo de nieve que se quedan atrás y caen despacio.
        let dust = CAEmitterLayer()
        dust.frame = root.bounds
        dust.emitterShape = .point
        dust.emitterPosition = tail[0]
        let star = CAEmitterCell()
        star.contents = goldStar
        star.birthRate = 16; star.lifetime = 1.8; star.velocity = 22; star.emissionRange = .pi * 2
        star.scale = 0.06; star.scaleRange = 0.03; star.alphaSpeed = -0.55; star.yAcceleration = -22; star.spinRange = 3
        let powder = CAEmitterCell()
        powder.contents = softFlake
        powder.birthRate = 24; powder.lifetime = 1.3; powder.velocity = 16; powder.emissionRange = .pi * 2
        powder.scale = 0.07; powder.scaleRange = 0.03; powder.alphaSpeed = -0.75; powder.yAcceleration = -18
        dust.emitterCells = [star, powder]
        root.addSublayer(dust)
        root.addSublayer(sleigh)

        var hurried = false
        CATransaction.begin()
        CATransaction.setCompletionBlock { [weak self] in
            if hurried { return }
            sleigh.removeFromSuperlayer()
            dust.birthRate = 0
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { dust.removeFromSuperlayer() }
            self?.busy = false
            self?.forgetHurry(sleigh)
        }
        move(sleigh, through: path, duration: duration)
        move(dust, through: tail, duration: duration, key: "emitterPosition")
        CATransaction.commit()
        let bells = Sounds.shared.follow("sleigh_bells", volume: 0.55, duration: duration) { f in
            Sounds.pan(x: x0 + (x1 - x0) * CGFloat(f), width: w)
        }
        // Clic en el trineo: sale disparado hacia arriba con un buen rastro de estrellas.
        hurries.append((sleigh, rig, { [weak self] in
            guard let self else { return }
            hurried = true
            let cur = sleigh.presentation()?.position ?? sleigh.position
            let exit = CGPoint(x: x1, y: min(h + 80, cur.y + 220))
            let mid = CGPoint(x: cur.x + (x1 - cur.x) * 0.45, y: cur.y + 60)
            let off = CGPoint(x: -dir * (half - 10), y: -16)
            star.birthRate = 60
            dust.emitterCells = [star, powder]
            self.move(sleigh, through: [cur, mid, exit], duration: 1.2)
            self.move(dust, through: [cur, mid, exit].map { CGPoint(x: $0.x + off.x, y: $0.y + off.y) },
                      duration: 1.2, key: "emitterPosition")
            bells?.setVolume(0, fadeDuration: 1.3)
            Sounds.shared.play("whoosh", volume: 0.6, pan: Sounds.pan(x: cur.x, width: w))
            Sounds.shared.play("pop", volume: 0.4)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.3) {
                sleigh.removeFromSuperlayer()
                dust.birthRate = 0
                bells?.stop()
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { dust.removeFromSuperlayer() }
                self.busy = false
            }
        }))
        // Por si acaso: el paso termina sí o sí al acabar el recorrido.
        DispatchQueue.main.asyncAfter(deadline: .now() + duration + 0.5) { [weak self] in
            sleigh.removeFromSuperlayer()
            dust.birthRate = 0
            self?.busy = false
            self?.forgetHurry(sleigh)
        }
    }

    /// Los Reyes Magos cruzan en camello por abajo, siguiendo a la estrella.
    func kings(on rig: ScreenRig) {
        guard !busy else { return }
        let camels = ["melchor", "gaspar", "baltasar"].compactMap { sprite(spriteFrames("king_\($0)"), frameTime: 0.14) }
        guard camels.count == 3 else { return }
        busy = true
        let root = rig.top.host.root
        let w = rig.frame.width, h = rig.frame.height
        let ltr = Bool.random()
        let dir: CGFloat = ltr ? 1 : -1
        // Justo por encima del Dock.
        let ground = rig.screen.visibleFrame.minY - rig.frame.minY
        let spacing: CGFloat = 150
        let distance = w + 160 + spacing * 2
        let speed: CGFloat = 62
        let duration = CFTimeInterval(distance / speed)

        for (i, camel) in camels.enumerated() {
            if !ltr { camel.transform = CATransform3DMakeScale(-1, 1, 1) }
            let y = ground + camel.bounds.height / 2 - 6
            let x0 = (ltr ? -80 : w + 80) - dir * CGFloat(i) * spacing
            var path: [CGPoint] = []
            for k in 0...60 {
                let t = CGFloat(k) / 60
                path.append(CGPoint(x: x0 + dir * distance * t, y: y + abs(sin(t * 70 + CGFloat(i)))) )
            }
            root.addSublayer(camel)
            move(camel, through: path, duration: duration)
        }

        // La estrella, delante de la caravana y en lo alto, parpadeando.
        let star: CALayer = sprite(spriteFrames("star"), frameTime: 0.12) ?? {
            let l = CALayer()
            l.contents = goldStar
            l.bounds = CGRect(x: 0, y: 0, width: 38, height: 38)
            return l
        }()
        if !ltr { star.transform = CATransform3DMakeScale(-1, 1, 1) }
        root.addSublayer(star)
        let sy = h * 0.84
        let sx0 = (ltr ? -80 : w + 80) + dir * 260
        move(star, through: [CGPoint(x: sx0, y: sy), CGPoint(x: sx0 + dir * distance, y: sy)], duration: duration)
        let twinkle = CABasicAnimation(keyPath: "opacity")
        twinkle.fromValue = 0.85
        twinkle.toValue = 1
        twinkle.duration = 0.9
        twinkle.autoreverses = true
        twinkle.repeatCount = .infinity
        star.add(twinkle, forKey: "twinkle")
        let camelX0 = ltr ? -80 : w + 80
        Sounds.shared.follow("camel_bells", volume: 0.45, duration: duration) { f in
            Sounds.pan(x: camelX0 + dir * distance * CGFloat(f) - dir * spacing, width: w)
        }

        // La estrella parpadea sin fin, así que el final se marca con un temporizador.
        DispatchQueue.main.asyncAfter(deadline: .now() + duration + 0.2) { [weak self] in
            camels.forEach { $0.removeFromSuperlayer() }
            star.removeFromSuperlayer()
            self?.busy = false
        }
    }

    /// Lluvia de estrellas fugaces durante un rato: cruzan en diagonal y, si chocan
    /// con una ventana, revientan en chispas doradas.
    func meteorShower(on rig: ScreenRig, piles: PileManager, duration: TimeInterval = 20) {
        let end = CACurrentMediaTime() + duration
        func next() {
            guard CACurrentMediaTime() < end else { return }
            meteor(on: rig, piles: piles)
            DispatchQueue.main.asyncAfter(deadline: .now() + Double.random(in: 0.5...1.6)) { next() }
        }
        next()
    }

    func meteor(on rig: ScreenRig, piles: PileManager) {
        guard let star = sprite(spriteFrames("star"), frameTime: 0.08) else { return }
        let root = rig.top.host.root
        let w = rig.frame.width, h = rig.frame.height
        let ltr = Bool.random()
        let angle = CGFloat.random(in: 0.3...0.62)                  // por debajo de la horizontal
        let speed = CGFloat.random(in: 950...1400)
        let v = CGVector(dx: (ltr ? 1 : -1) * cos(angle) * speed, dy: -sin(angle) * speed)
        var pos = CGPoint(x: rig.frame.minX + CGFloat.random(in: -0.1...0.9) * w + (ltr ? 0 : 0.2 * w),
                          y: rig.frame.minY + h + 30)
        let windows = piles.lastWindows
        var points = [rig.local(pos)]
        var hit: SeenWindow?
        let dt: CGFloat = 1.0 / 120
        var steps = 0
        while steps < 480 {
            steps += 1
            pos.x += v.dx * dt
            pos.y += v.dy * dt
            if steps % 3 == 0 { points.append(rig.local(pos)) }
            if let win = windows.first(where: { $0.rect.contains(pos) }) { hit = win; break }
            if pos.y < rig.frame.minY - 40 || pos.x < rig.frame.minX - 120 || pos.x > rig.frame.maxX + 120 { break }
        }
        points.append(rig.local(pos))
        let duration = CFTimeInterval(CGFloat(steps) * dt)
        star.transform = CATransform3DMakeRotation(atan2(v.dy, v.dx), 0, 0, 1)
        star.transform = CATransform3DScale(star.transform, 0.8, 0.8, 1)
        root.addSublayer(star)
        let impact = rig.local(pos)
        CATransaction.begin()
        CATransaction.setCompletionBlock {
            star.removeFromSuperlayer()
            guard hit != nil else { return }
            // Chispas doradas y un destello.
            var items: [(CGPoint, CGVector)] = []
            for _ in 0..<14 {
                let a = CGFloat.random(in: 0...(2 * .pi))
                let s = CGFloat.random(in: 80...300)
                items.append((impact, CGVector(dx: cos(a) * s - v.dx * 0.08, dy: abs(sin(a)) * s * 0.8 + 60)))
            }
            piles.flingChunks(items, in: rig, size: 2...4.5, color: CGColor(red: 1, green: 0.84, blue: 0.4, alpha: 1))
            let flash = CALayer()
            flash.bounds = CGRect(x: 0, y: 0, width: 40, height: 40)
            flash.cornerRadius = 20
            flash.position = impact
            flash.backgroundColor = CGColor(red: 1, green: 0.95, blue: 0.75, alpha: 0.9)
            flash.shadowColor = CGColor(red: 1, green: 0.85, blue: 0.4, alpha: 1)
            flash.shadowOpacity = 1
            flash.shadowRadius = 14
            flash.shadowOffset = .zero
            root.addSublayer(flash)
            CATransaction.begin()
            CATransaction.setCompletionBlock { flash.removeFromSuperlayer() }
            let grow = CABasicAnimation(keyPath: "transform.scale")
            grow.fromValue = 0.2
            grow.toValue = 1.6
            let fade = CABasicAnimation(keyPath: "opacity")
            fade.fromValue = 1
            fade.toValue = 0
            let g = CAAnimationGroup()
            g.animations = [grow, fade]
            g.duration = 0.35
            flash.opacity = 0
            flash.add(g, forKey: "flash")
            CATransaction.commit()
            Sounds.shared.play("tink", volume: 0.35, pan: Sounds.pan(x: impact.x, width: w))
        }
        let fly = CAKeyframeAnimation(keyPath: "position")
        fly.values = points.map { NSValue(point: $0) }
        fly.duration = duration
        star.position = points.last!
        star.add(fly, forKey: "fly")
        CATransaction.commit()
    }

    /// La quitanieves va por el borde de abajo, por delante del Dock, de derecha a
    /// izquierda: limpia la tira de nieve y empuja un montón que crece delante de la
    /// pala, con una bola rodando. Al llegar a la izquierda, el montón se hace bolas.
    func plow(ground: GroundSnow, done: @escaping (Int) -> Void) {
        guard let truck = sprite(spriteFrames("plow"), frameTime: 0.12) else { return }
        let rig = ground.rig
        let root = rig.front.host.root
        let w = rig.frame.width
        let half = truck.bounds.width / 2
        let y = truck.bounds.height / 2 - 2
        let x0 = w + half + 20
        let stop = SnowballPile.size.width + 18 + half       // se para junto al montón de bolas
        let speed: CGFloat = 140
        let duration = CFTimeInterval((x0 - stop) / speed)
        let snow = max(0.3, ground.amount)
        // Cara de la pala en el dibujo: a unos 17 puntos del borde izquierdo del sprite.
        let k = Prefs.artScale
        let bladeX: (CGFloat) -> CGFloat = { $0 - half + 17 * k }
        // Altura media de la nieve del suelo: lo que la pala va recogiendo por cada punto que avanza.
        let depth = GroundSnow.maxH * snow * 0.7

        // Nieve que se desmorona por delante del montón, cayendo hacia el lado que avanza.
        let spray = CAEmitterLayer()
        spray.frame = root.bounds
        spray.emitterShape = .line
        spray.emitterSize = CGSize(width: 10, height: 1)
        let cell = CAEmitterCell()
        cell.contents = softFlake
        cell.birthRate = Float(14 + 30 * snow)
        cell.lifetime = 0.7
        cell.velocity = 40
        cell.velocityRange = 25
        cell.emissionLongitude = .pi * 0.85
        cell.emissionRange = .pi / 6
        cell.yAcceleration = -300
        cell.scale = 0.08
        cell.scaleRange = 0.04
        cell.alphaSpeed = -1.1
        spray.emitterCells = [cell]

        root.addSublayer(spray)
        root.addSublayer(truck)
        truck.position = CGPoint(x: x0, y: y)
        var rate: Double = 1        // con un clic, ¡a toda prisa!
        var progress: Double = 0
        var lastT = CACurrentMediaTime()

        let engine = Sounds.shared.follow("plow_engine", volume: 0.5, duration: duration + 2.4) { f in
            let t = f * (duration + 2.4)
            let x = t < duration ? x0 + (stop - x0) * CGFloat(t / duration) : stop
            return Sounds.pan(x: x, width: w)
        }

        hurries.append((truck, rig, {
            rate = 7
            engine?.setVolume(0, fadeDuration: 0.4)
            Sounds.shared.play("whoosh", volume: 0.5)
            Sounds.shared.play("sleigh_bells", volume: 0.35)
        }))
        let timer = Timer(timeInterval: 1.0 / 30, repeats: true) { [weak self] t in
            let now = CACurrentMediaTime()
            progress += (now - lastT) * rate
            lastT = now
            let f = min(1, CGFloat(progress / duration))
            let tx = x0 + (stop - x0) * f
            let bx = bladeX(tx)
            // La pala empuja la nieve del propio suelo: detrás queda limpio y delante se
            // va formando un montón que crece con lo recogido.
            let pushed = max(0, w - bx)          // tramo ya barrido
            ground.clearedFrom = bx + 17 * k
            ground.bladeX = bx
            ground.bermPhase += CGFloat(1.0 / 30 * rate) * 2.4   // la nieve rueda por delante
            ground.berm = min(24 * k, 3 + 0.24 * sqrt(pushed * depth))
            ground.redraw()
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            truck.position = CGPoint(x: tx, y: y)
            spray.emitterPosition = CGPoint(x: bx - ground.berm * 0.6, y: ground.berm * 0.95 + 2)
            CATransaction.commit()
            if f >= 1 {
                t.invalidate()
                spray.birthRate = 0
                let n = max(1, Int((snow * 4).rounded()))
                // El montón se convierte en bolas: se va hundiendo mientras salen.
                let startBerm = ground.berm
                let t0 = CACurrentMediaTime()
                let sink = Timer(timeInterval: 1.0 / 30, repeats: true) { st in
                    let k = min(1, CGFloat((CACurrentMediaTime() - t0) / 0.4))
                    ground.berm = startBerm * (1 - k)
                    ground.amount = max(0.05, ground.amount * (1 - k * 0.2))
                    ground.redraw()
                    if k >= 1 {
                        st.invalidate()
                        ground.bladeX = nil
                        ground.berm = 0
                        ground.amount = 0.05
                        ground.clearedFrom = nil
                        ground.redraw()
                    }
                }
                RunLoop.main.add(sink, forMode: .common)
                done(n)
                // Da la vuelta (se "gira" encogiéndose de lado) y se va por la derecha de frente.
                Sounds.shared.play("backup_beep", volume: 0.35, pan: Sounds.pan(x: stop, width: w))
                let turn = CAKeyframeAnimation(keyPath: "transform")
                turn.values = [CATransform3DIdentity,
                               CATransform3DMakeScale(0.05, 0.96, 1),
                               CATransform3DMakeScale(-1, 1, 1)].map { NSValue(caTransform3D: $0) }
                turn.keyTimes = [0, 0.5, 1]
                turn.duration = 0.45
                turn.beginTime = CACurrentMediaTime() + 0.2
                turn.fillMode = .backwards
                truck.transform = CATransform3DMakeScale(-1, 1, 1)
                truck.add(turn, forKey: "turn")
                self?.forgetHurry(truck)
                let back = CFTimeInterval((x0 - stop) / 420) / (rate > 1 ? 3 : 1)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) {
                    self?.move(truck, through: [CGPoint(x: stop, y: y), CGPoint(x: x0, y: y)], duration: back + 0.3)
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + back + 1.2) {
                    truck.removeFromSuperlayer()
                    spray.removeFromSuperlayer()
                }
            }
        }
        RunLoop.main.add(timer, forMode: .common)
    }

    /// Un elfo pasea por encima de la nieve cuajada de una ventana, dejando huellas.
    func elf(piles: PileManager) {
        guard !busy, let spot = piles.elfSpot(), let elf = sprite(spriteFrames("elf"), frameTime: 0.11) else { return }
        busy = true
        let (pile, seg, rig) = spot
        let startRect = pile.rect
        let maxH = Prefs.intensity.maxPile
        let ltr = Bool.random()
        if !ltr { elf.transform = CATransform3DMakeScale(-1, 1, 1) }
        let a = seg.lowerBound + 34, b = seg.upperBound - 34
        let from = ltr ? a : b, to = ltr ? b : a
        let speed: CGFloat = 46
        let duration = CFTimeInterval(abs(to - from) / speed)

        func feet(_ x: CGFloat) -> CGPoint {
            let h = pile.height(at: x - pile.rect.minX, maxH: maxH)
            return rig.local(CGPoint(x: x, y: pile.rect.maxY + h * 0.8 + elf.bounds.height / 2 - 4))
        }
        var path: [CGPoint] = []
        for k in 0...40 {
            let x = from + (to - from) * CGFloat(k) / 40
            var p = feet(x)
            p.y += abs(sin(CGFloat(k) * 1.3)) * 1.5
            path.append(p)
        }
        rig.caps.addSublayer(elf)
        move(elf, through: path, duration: duration)

        // Huellas y, si la ventana se mueve, el elfo se cae.
        let start = CACurrentMediaTime()
        let timer = Timer(timeInterval: 0.3, repeats: true) { [weak self] t in
            let f = CGFloat((CACurrentMediaTime() - start) / duration)
            if pile.rect != startRect || pile.layer == nil {
                t.invalidate()
                self?.elfFalls(elf)
                return
            }
            if f >= 1 {
                t.invalidate()
                self?.elfLeaves(elf)
                return
            }
            let x = from + (to - from) * f
            piles.footprint(pile, atX: x)
            Sounds.shared.play("tink", volume: 0.18, pan: Sounds.pan(x: x - rig.frame.minX, width: rig.frame.width))
        }
        RunLoop.main.add(timer, forMode: .common)
    }

    // MARK: El elfo que recoge el jardín

    /// Elfo que llega andando desde el borde más cercano hasta `x` (coordenadas locales).
    /// Devuelve el elfo, de qué lado viene (+1 izquierda) y cuánto tarda.
    private func elfArrives(to x: CGFloat, footY: CGFloat, in rig: ScreenRig) -> (CALayer, CGFloat, CFTimeInterval)? {
        guard let elf = sprite(spriteFrames("elf"), frameTime: 0.11) else { return nil }
        let w = rig.frame.width
        let dir: CGFloat = x < w / 2 ? 1 : -1
        let startX = dir > 0 ? -elf.bounds.width : w + elf.bounds.width
        let y = footY + elf.bounds.height / 2 - 3
        if dir < 0 { elf.transform = CATransform3DMakeScale(-1, 1, 1) }
        let duration = CFTimeInterval(min(4.5, max(1.2, abs(x - startX) / 190)))
        var path: [CGPoint] = []
        for k in 0...30 {
            let f = CGFloat(k) / 30
            path.append(CGPoint(x: startX + (x - startX) * f, y: y + abs(sin(f * 22)) * 1.5))
        }
        elf.position = path[0]
        rig.top.host.root.addSublayer(elf)
        move(elf, through: path, duration: duration)
        for k in stride(from: 0.0, to: duration, by: 0.3) {
            Sounds.shared.play("tink", volume: 0.12, pan: Sounds.pan(x: x, width: w), delay: k)
        }
        return (elf, dir, duration)
    }

    /// El elfo se va por donde ha venido; `carry` se arrastra con él.
    private func elfGoesHome(_ elf: CALayer, dir: CGFloat, carry: CALayer? = nil, in rig: ScreenRig, done: @escaping () -> Void) {
        let w = rig.frame.width
        let endX = dir > 0 ? -elf.bounds.width - 140 : w + elf.bounds.width + 140
        let dx = endX - elf.position.x
        let duration = CFTimeInterval(min(5, max(1.2, abs(dx) / (carry == nil ? 190 : 120))))
        elf.transform = CATransform3DMakeScale(dir > 0 ? -1 : 1, 1, 1)
        CATransaction.begin()
        CATransaction.setCompletionBlock {
            elf.removeFromSuperlayer()
            carry?.removeFromSuperlayer()
            done()
        }
        for l in [elf, carry].compactMap({ $0 }) {
            let a = CABasicAnimation(keyPath: "position.x")
            a.fromValue = l.position.x
            a.toValue = l.position.x + dx
            a.duration = duration
            l.position.x += dx
            l.add(a, forKey: "leave")
        }
        if carry != nil {
            // Tirar del árbol cuesta: el elfo va inclinado y a tirones.
            let tug = CAKeyframeAnimation(keyPath: "transform.rotation.z")
            tug.values = [0, dir * 0.12, dir * 0.05, dir * 0.12]
            tug.duration = 0.5
            tug.repeatCount = .infinity
            elf.add(tug, forKey: "tug")
            for k in stride(from: 0.0, to: duration, by: 0.5) {
                Sounds.shared.play("fluff", volume: 0.15, delay: k)
            }
        }
        CATransaction.commit()
    }

    private func dots(_ n: Int, color: CGColor, at p: CGPoint, spread: ClosedRange<CGFloat>, up: ClosedRange<CGFloat>,
                      size: ClosedRange<CGFloat>, delay: CFTimeInterval, in host: CALayer, square: Bool = false) {
        for _ in 0..<n {
            let d = CALayer()
            let r = CGFloat.random(in: size)
            d.bounds = CGRect(x: 0, y: 0, width: r * 2, height: r * (square ? 1.2 : 2))
            d.cornerRadius = square ? 0.6 : r
            d.backgroundColor = color
            d.position = p
            d.opacity = 0
            host.addSublayer(d)
            let dx = CGFloat.random(in: spread) * (Bool.random() ? 1 : -1)
            let path = CGMutablePath()
            path.move(to: p)
            path.addQuadCurve(to: CGPoint(x: p.x + dx, y: p.y - 6),
                              control: CGPoint(x: p.x + dx * 0.5, y: p.y + CGFloat.random(in: up) * 2))
            let fly = CAKeyframeAnimation(keyPath: "position")
            fly.path = path
            let fade = CAKeyframeAnimation(keyPath: "opacity")
            fade.values = [1, 1, 0]
            fade.keyTimes = [0, 0.7, 1]
            let spin = CABasicAnimation(keyPath: "transform.rotation.z")
            spin.toValue = CGFloat.random(in: -6...6)
            let g = CAAnimationGroup()
            g.animations = [fly, fade, spin]
            g.duration = Double.random(in: 0.45...0.7)
            g.beginTime = CACurrentMediaTime() + delay
            g.fillMode = .both
            g.isRemovedOnCompletion = false
            d.add(g, forKey: "fly")
            DispatchQueue.main.asyncAfter(deadline: .now() + delay + 1) { d.removeFromSuperlayer() }
        }
    }

    /// El elfo llega con un farolillo, lo acerca al muñeco y lo derrite en un charco.
    func melt(_ item: YardItem, in rig: ScreenRig, done: @escaping () -> Void) {
        let f = item.window.frame
        let foot = rig.local(CGPoint(x: f.midX, y: f.minY))
        let host = rig.top.host.root
        let side: CGFloat = foot.x < rig.frame.width / 2 ? 1 : -1
        let standX = foot.x - side * (f.width / 2 + 14 * Prefs.artScale)
        guard let (elf, dir, walk) = elfArrives(to: standX, footY: foot.y, in: rig) else {
            item.window.orderOut(nil); done(); return
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + walk) { [weak self] in
            guard let self else { return }
            // Farolillo: un resplandor que parpadea en la mano del elfo.
            let glow = CALayer()
            glow.bounds = CGRect(x: 0, y: 0, width: 7, height: 7)
            glow.cornerRadius = 3.5
            glow.backgroundColor = CGColor(red: 1, green: 0.72, blue: 0.3, alpha: 1)
            glow.shadowColor = glow.backgroundColor
            glow.shadowOpacity = 1
            glow.shadowRadius = 9
            glow.shadowOffset = .zero
            glow.position = CGPoint(x: elf.position.x + dir * elf.bounds.width * 0.42, y: elf.position.y + 2)
            host.addSublayer(glow)
            let flicker = CAKeyframeAnimation(keyPath: "transform.scale")
            flicker.values = [1, 1.35, 0.9, 1.25, 1]
            flicker.duration = 0.4
            flicker.repeatCount = .infinity
            glow.add(flicker, forKey: "flicker")
            self.meltInPlace(item, in: rig) {
                done()
                glow.removeFromSuperlayer()
                self.elfGoesHome(elf, dir: dir, in: rig) {}
            }
        }
    }

    /// El muñeco se derrite donde está: se aplasta, echa vapor y deja un charco que se seca.
    func meltInPlace(_ item: YardItem, in rig: ScreenRig, melt: CFTimeInterval = 2.8, done: @escaping () -> Void) {
        let f = item.window.frame
        let foot = rig.local(CGPoint(x: f.midX, y: f.minY))
        let host = rig.top.host.root
        let puddle = CAShapeLayer()
        let pw = f.width * 1.25
        puddle.path = CGPath(ellipseIn: CGRect(x: -pw / 2, y: -4, width: pw, height: 8), transform: nil)
        puddle.fillColor = CGColor(red: 0.72, green: 0.86, blue: 1, alpha: 0.55)
        puddle.position = CGPoint(x: foot.x, y: foot.y + 1)
        host.addSublayer(puddle)

        let k = Prefs.artScale
        let bw = item.baseSize.width
        let from = CGAffineTransform(scaleX: k, y: k)
        let to = CGAffineTransform(translationX: -0.1 * k * bw, y: 0).scaledBy(x: 1.2 * k, y: 0.02 * k)
        let squash = CABasicAnimation(keyPath: "transform")
        squash.fromValue = NSValue(caTransform3D: CATransform3DMakeAffineTransform(from))
        squash.toValue = NSValue(caTransform3D: CATransform3DMakeAffineTransform(to))
        squash.duration = melt
        squash.timingFunction = CAMediaTimingFunction(name: .easeIn)
        item.stage.setAffineTransform(to)
        item.stage.add(squash, forKey: "melt")
        let grow = CABasicAnimation(keyPath: "transform.scale")
        grow.fromValue = 0.05
        grow.toValue = 1
        grow.duration = melt
        puddle.add(grow, forKey: "grow")
        let steps = Int(melt / 0.3)
        for i in 0..<steps {
            let t = Double(i) * 0.3
            dots(2, color: CGColor(gray: 1, alpha: 0.7),
                 at: CGPoint(x: foot.x + CGFloat.random(in: -12...12), y: foot.y + f.height * 0.5 * CGFloat(1 - t / melt)),
                 spread: 2...8, up: 10...22, size: 2...4, delay: t, in: host)
            Sounds.shared.play("tink", volume: 0.1, delay: t + 0.1)
        }
        Sounds.shared.play("fluff", volume: 0.3, delay: 0.2)
        Sounds.shared.play("splat", volume: 0.25, delay: melt - 0.2)
        DispatchQueue.main.asyncAfter(deadline: .now() + melt + 0.1) {
            done()
            CATransaction.begin()
            CATransaction.setCompletionBlock { puddle.removeFromSuperlayer() }
            let dry = CABasicAnimation(keyPath: "opacity")
            dry.fromValue = 1
            dry.toValue = 0
            dry.duration = 6
            dry.beginTime = CACurrentMediaTime() + 2
            dry.fillMode = .backwards
            puddle.opacity = 0
            puddle.add(dry, forKey: "dry")
            CATransaction.commit()
        }
    }

    /// El elfo tala el árbol a hachazos, el árbol cae y se lo lleva a rastras.
    func chop(_ item: YardItem, in rig: ScreenRig, done: @escaping () -> Void) {
        let f = item.window.frame
        let foot = rig.local(CGPoint(x: f.midX, y: f.minY))
        let host = rig.top.host.root
        let side: CGFloat = foot.x < rig.frame.width / 2 ? 1 : -1
        let standX = foot.x - side * (12 * Prefs.artScale + 14)
        guard let (elf, dir, walk) = elfArrives(to: standX, footY: foot.y, in: rig) else {
            item.window.orderOut(nil); done(); return
        }
        let hits = 4
        let hitTime: CFTimeInterval = 0.42
        DispatchQueue.main.asyncAfter(deadline: .now() + walk) { [weak self] in
            guard let self else { return }
            let trunk = CGPoint(x: foot.x, y: foot.y + 6)
            for i in 0..<hits {
                let t = Double(i) * hitTime
                let swing = CAKeyframeAnimation(keyPath: "transform.rotation.z")
                swing.values = [0, -dir * 0.35, dir * 0.15, 0]
                swing.keyTimes = [0, 0.4, 0.6, 1]
                swing.duration = hitTime
                swing.beginTime = CACurrentMediaTime() + t
                elf.add(swing, forKey: "swing\(i)")
                self.dots(5, color: CGColor(red: 0.56, green: 0.37, blue: 0.2, alpha: 1), at: trunk, spread: 6...22, up: 8...18,
                          size: 1.2...2.4, delay: t + hitTime * 0.5, in: host, square: true)
                self.dots(3, color: snowWhite, at: CGPoint(x: foot.x, y: foot.y + f.height * 0.6), spread: 4...16, up: 2...8,
                          size: 1.2...2.2, delay: t + hitTime * 0.5, in: host)
                Sounds.shared.play("thud", volume: 0.35, pan: Sounds.pan(x: foot.x, width: rig.frame.width), delay: t + hitTime * 0.5)
                Sounds.shared.play("tink", volume: 0.25, delay: t + hitTime * 0.5)
            }
            if let body = item.parts["body"] {
                let shiver = CAKeyframeAnimation(keyPath: "transform.rotation.z")
                shiver.values = [0, 0.03, -0.03, 0.02, 0]
                shiver.duration = hitTime
                shiver.repeatCount = Float(hits)
                shiver.beginTime = CACurrentMediaTime() + hitTime * 0.5
                body.add(shiver, forKey: "shiver")
            }

            DispatchQueue.main.asyncAfter(deadline: .now() + Double(hits) * hitTime + 0.1) {
                // El árbol pasa a ser una capa suelta y cae hacia el otro lado.
                let tree = CALayer()
                tree.contents = item.snapshot()
                tree.contentsScale = 2
                tree.bounds = CGRect(origin: .zero, size: item.size)
                tree.anchorPoint = CGPoint(x: 0.5, y: 0.04)
                tree.position = CGPoint(x: foot.x, y: foot.y + item.size.height * 0.04)
                host.addSublayer(tree)
                done()
                let angle = -dir * (.pi / 2 - 0.06)
                CATransaction.begin()
                CATransaction.setCompletionBlock {
                    let tip = CGPoint(x: foot.x + dir * item.size.height * 0.7, y: foot.y + 4)
                    self.dots(12, color: snowWhite, at: tip, spread: 6...40, up: 6...20, size: 1.5...3.2, delay: 0, in: host)
                    Sounds.shared.play("thud", volume: 0.7, pan: Sounds.pan(x: tip.x, width: rig.frame.width))
                    Sounds.shared.play("fluff", volume: 0.5)
                    let bounce = CAKeyframeAnimation(keyPath: "transform.rotation.z")
                    bounce.values = [angle, angle + dir * 0.08, angle]
                    bounce.duration = 0.3
                    tree.add(bounce, forKey: "bounce")
                    // El elfo coge el tronco y tira hacia su lado.
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                        self.elfGoesHome(elf, dir: dir, carry: tree, in: rig) {}
                    }
                }
                let fall = CABasicAnimation(keyPath: "transform.rotation.z")
                fall.fromValue = 0
                fall.toValue = angle
                fall.duration = 0.75
                fall.timingFunction = CAMediaTimingFunction(controlPoints: 0.55, 0, 0.9, 0.6)
                tree.transform = CATransform3DMakeRotation(angle, 0, 0, 1)
                tree.add(fall, forKey: "fall")
                Sounds.shared.play("whoosh", volume: 0.3)
                CATransaction.commit()
            }
        }
    }

    private func elfLeaves(_ elf: CALayer) {
        CATransaction.begin()
        CATransaction.setCompletionBlock { [weak self] in elf.removeFromSuperlayer(); self?.busy = false }
        let hop = CAKeyframeAnimation(keyPath: "position.y")
        let y = elf.position.y
        hop.values = [y, y + 14, y]
        hop.duration = 0.35
        let fade = CABasicAnimation(keyPath: "opacity")
        fade.fromValue = 1
        fade.toValue = 0
        fade.beginTime = CACurrentMediaTime() + 0.3
        fade.duration = 0.5
        fade.fillMode = .backwards
        elf.opacity = 0
        elf.add(hop, forKey: "hop")
        elf.add(fade, forKey: "fade")
        CATransaction.commit()
    }

    private func elfFalls(_ elf: CALayer) {
        let p = elf.presentation()?.position ?? elf.position
        elf.removeAllAnimations()
        elf.position = p
        CATransaction.begin()
        CATransaction.setCompletionBlock { [weak self] in elf.removeFromSuperlayer(); self?.busy = false }
        let fall = CAKeyframeAnimation(keyPath: "position")
        fall.values = [p, CGPoint(x: p.x, y: p.y + 18), CGPoint(x: p.x + 10, y: p.y - 500)].map { NSValue(point: $0) }
        fall.keyTimes = [0, 0.2, 1]
        fall.timingFunctions = [CAMediaTimingFunction(name: .easeOut), CAMediaTimingFunction(name: .easeIn)]
        fall.duration = 1.2
        let spin = CABasicAnimation(keyPath: "transform.rotation.z")
        spin.toValue = CGFloat.pi * 2
        spin.duration = 1.2
        elf.position = CGPoint(x: p.x + 10, y: p.y - 500)
        elf.add(fall, forKey: "fall")
        elf.add(spin, forKey: "spin")
        CATransaction.commit()
    }
}

// MARK: - Nieve en el suelo

/// La nieve que se va juntando abajo del todo, justo encima del Dock.
final class GroundSnow {
    let layer = CAShapeLayer()
    var amount: CGFloat = 0
    /// Mientras pasa la quitanieves: desde esta x (local) hacia la derecha ya está limpio.
    var clearedFrom: CGFloat?
    /// Pala de la quitanieves (x local) y altura del montón que va empujando delante.
    var bladeX: CGFloat?
    var berm: CGFloat = 0
    var bermPhase: CGFloat = 0
    private var drawnAmount: CGFloat = -1
    private let seed = CGFloat.random(in: 0...100)
    static let maxH: CGFloat = 13
    static var meltBoost: CGFloat = 1
    /// Surcos que deja el cursor al pasar despacio; se rellenan solos.
    private var furrows: [(x: CGFloat, depth: CGFloat)] = []
    let rig: ScreenRig
    /// Abajo del todo de la pantalla (por delante del Dock, como la nieve de verdad).
    var baseY: CGFloat { 0 }

    init(rig: ScreenRig) {
        self.rig = rig
        layer.fillColor = snowWhite
        layer.shadowColor = snowShadow
        layer.shadowOpacity = 0.25
        layer.shadowRadius = 2
        layer.shadowOffset = CGSize(width: 0, height: 1)
        layer.contentsScale = rig.screen.backingScaleFactor
        rig.front.host.root.addSublayer(layer)
    }

    func remove() { layer.removeFromSuperlayer() }

    func height(at x: CGFloat) -> CGFloat {
        let w = rig.frame.width
        var n = 0.68 + 0.18 * sin(x / 53 + seed) + 0.1 * sin(x / 17 + seed * 2) + 0.05 * sin(x / 6 + seed * 3)
        // En las esquinas la nieve se amontona un poco más.
        n *= 1 + 0.45 * exp(-x / 50) + 0.45 * exp(-(w - x) / 50)
        if let c = clearedFrom { n *= 1 - 0.92 * smoothstep(c - 12, c + 12, x) }
        for f in furrows where abs(f.x - x) < 30 {
            let d = (x - f.x) / 9
            n *= 1 - f.depth * exp(-d * d / 2)
        }
        var h = GroundSnow.maxH * amount * max(0.12, n)
        // El montón delante de la pala: pegado a ella, con la cara casi vertical contra la
        // pala y una ladera irregular que se derrama hacia delante.
        // Montón delante de la pala: nace un poco por debajo de la pala (que lo tapa),
        // sube rápido, hace una cresta redondeada cerca de ella y baja en una ladera larga.
        // Los bultos se mueven con la pala y "ruedan", así no parece una pared.
        if let b = bladeX, berm > 0.5 {
            // Empieza por debajo de la pala (11 pt detrás de su cara), donde el dibujo la tapa,
            // así no queda un hueco ni una pared entre la pala y la nieve.
            let len = max(14, berm * 3.6)
            let u = (b + 11 * Prefs.artScale - x) / len
            if u >= 0 && u < 1 {
                let rise = smoothstep(0, 0.32, u)
                let shape = (0.3 + 0.7 * rise) * pow(1 - u, 1.4) / 0.62
                let rel = b - x
                let lumps = 1 + 0.06 * sin(rel / 7 - bermPhase) * (1 - u)      // ondulación suave, sin picos
                h += berm * shape * lumps
            }
        }
        return h
    }

    /// El cursor pasa por la nieve: deja un surco.
    func carve(atX x: CGFloat) {
        guard amount > 0.1 else { return }
        if let i = furrows.firstIndex(where: { abs($0.x - x) < 5 }) {
            furrows[i].depth = min(0.85, furrows[i].depth + 0.25)
        } else {
            furrows.append((x, 0.6))
            if furrows.count > 60 { furrows.removeFirst() }
        }
        redraw()
    }

    func grow(dt: CGFloat, snowing: Bool, rate: Float) {
        let g: CGFloat = snowing ? CGFloat(rate) / 300 : -GroundSnow.meltBoost / 600
        amount = min(1, max(0, amount + g * dt))
        if !furrows.isEmpty {
            for i in furrows.indices { furrows[i].depth -= dt / (snowing ? 30 : 90) }
            furrows.removeAll { $0.depth <= 0 }
            redraw()
        } else if abs(amount - drawnAmount) > 0.01 { redraw() }
    }

    func redraw() {
        drawnAmount = amount
        let w = rig.frame.width
        let path = CGMutablePath()
        if amount > 0.01 {
            path.move(to: CGPoint(x: 0, y: baseY - 4))
            var x: CGFloat = 0
            while x <= w {
                path.addLine(to: CGPoint(x: x, y: baseY + height(at: x)))
                // Más detalle cerca de la pala, donde está el montón.
                if let b = bladeX, abs(x - b) < berm * 3 + 20 { x += 1.5 } else { x += 4 }
            }
            path.addLine(to: CGPoint(x: w, y: baseY + height(at: w)))
            path.addLine(to: CGPoint(x: w, y: baseY - 4))
            path.closeSubpath()
        }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        layer.path = path
        layer.shadowPath = path
        CATransaction.commit()
    }
}

// MARK: - Nieve sobre el Dock

/// Dónde está el Dock. Con permiso de Accesibilidad, exacto (y sabe si está oculto);
/// sin él, una estimación con el tamaño de los iconos y cuántos hay.
enum DockLocator {
    static var defaults: UserDefaults? { UserDefaults(suiteName: "com.apple.dock") }
    static var autohide: Bool { defaults?.bool(forKey: "autohide") ?? false }
    static var atBottom: Bool { (defaults?.string(forKey: "orientation") ?? "bottom") == "bottom" }

    /// Marco exacto por Accesibilidad (coordenadas de Cocoa), o nil si no hay permiso.
    static func exactFrame() -> CGRect? {
        guard AXIsProcessTrusted(),
              let dock = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.dock").first,
              let primary = NSScreen.screens.first else { return nil }
        let app = AXUIElementCreateApplication(dock.processIdentifier)
        var children: CFTypeRef?
        guard AXUIElementCopyAttributeValue(app, kAXChildrenAttribute as CFString, &children) == .success,
              let list = (children as? [AXUIElement])?.first else { return nil }
        var posRef: CFTypeRef?, sizeRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(list, kAXPositionAttribute as CFString, &posRef) == .success,
              AXUIElementCopyAttributeValue(list, kAXSizeAttribute as CFString, &sizeRef) == .success,
              let pv = posRef, let sv = sizeRef else { return nil }
        var pos = CGPoint.zero, size = CGSize.zero
        AXValueGetValue(pv as! AXValue, .cgPoint, &pos)
        AXValueGetValue(sv as! AXValue, .cgSize, &size)
        // Accesibilidad mide desde arriba a la izquierda; Cocoa desde abajo.
        return CGRect(x: pos.x, y: primary.frame.height - pos.y - size.height, width: size.width, height: size.height)
    }

    /// Estimación sin permisos: iconos fijos, apps abiertas que no lo son, recientes,
    /// carpetas y papelera, por el tamaño de icono configurado.
    static func estimatedFrame(on screen: NSScreen) -> CGRect {
        let d = defaults
        var t = CGFloat(d?.double(forKey: "tilesize") ?? 0)
        if t < 16 { t = 48 }
        let persistent = (d?.array(forKey: "persistent-apps") as? [[String: Any]]) ?? []
        let ids = Set(persistent.compactMap { ($0["tile-data"] as? [String: Any])?["bundle-identifier"] as? String })
        let running = NSWorkspace.shared.runningApplications.filter {
            $0.activationPolicy == .regular && $0.bundleIdentifier != "com.apple.finder" && !ids.contains($0.bundleIdentifier ?? "")
        }.count
        let showRecents = d?.object(forKey: "show-recents") as? Bool ?? true
        let recents = showRecents ? min(3, (d?.array(forKey: "recent-apps") ?? []).count) : 0
        let others = (d?.array(forKey: "persistent-others") ?? []).count
        let tiles = 1 + persistent.count + running + recents + others + 1
        let seps = 1 + (recents > 0 ? 1 : 0)
        let width = CGFloat(tiles) * t * 1.04 + CGFloat(seps) * t * 0.34 + t * 0.5
        let height = t * 1.32
        let f = screen.frame
        return CGRect(x: f.midX - width / 2, y: f.minY + 4, width: min(width, f.width - 20), height: height)
    }
}

/// El montón de nieve encima del Dock. Solo cuando el Dock se ve.
final class DockSnow {
    let layer = CAShapeLayer()
    var amount: CGFloat = 0
    let rig: ScreenRig
    private(set) var frame: CGRect?      // marco del Dock (global) si está visible
    private var drawnAmount: CGFloat = -1
    private var drawnFrame: CGRect = .zero
    private var shownByMouse = false
    private let seed = CGFloat.random(in: 0...100)
    static let maxH: CGFloat = 20

    init(rig: ScreenRig) {
        self.rig = rig
        layer.fillColor = snowWhite
        layer.shadowColor = snowShadow
        layer.shadowOpacity = 0.3
        layer.shadowRadius = 2
        layer.shadowOffset = CGSize(width: 0, height: -1)
        layer.contentsScale = rig.screen.backingScaleFactor
        layer.opacity = 0
        rig.front.host.root.addSublayer(layer)
    }

    func remove() { layer.removeFromSuperlayer() }

    /// Altura en el punto u (0…1 a lo ancho del Dock): más alta en el centro.
    func height(atUnit u: CGFloat) -> CGFloat {
        guard let f = frame else { return 0 }
        let x = u * f.width
        var n = 0.75 + 0.15 * sin(x / 41 + seed) + 0.08 * sin(x / 13 + seed * 2)
        n *= pow(max(0, sin(u * .pi)), 0.45)
        return DockSnow.maxH * amount * n
    }

    /// Cada vuelta: dónde está el Dock y si se ve; crecer o derretirse.
    func update(dt: CGFloat, snowing: Bool, rate: Float) {
        guard DockLocator.atBottom else { setFrame(nil); return }
        var f: CGRect?
        if let exact = DockLocator.exactFrame() {
            // Con permiso: oculto si está por debajo del borde de la pantalla.
            f = exact.minY >= rig.frame.minY - 1 ? exact : nil
        } else {
            let est = DockLocator.estimatedFrame(on: rig.screen)
            if !DockLocator.autohide {
                f = est
            } else {
                // Sin permiso y con ocultación: aparece al llevar el ratón al borde de abajo.
                let m = NSEvent.mouseLocation
                if m.y <= rig.frame.minY + 2 && m.x > est.minX && m.x < est.maxX { shownByMouse = true }
                if m.y > est.maxY + 30 || m.x < est.minX - 30 || m.x > est.maxX + 30 { shownByMouse = false }
                f = shownByMouse ? est : nil
            }
        }
        let g: CGFloat = snowing ? CGFloat(rate) / 220 : -1.0 / 600
        amount = min(1, max(0, amount + g * dt))
        setFrame(f)
    }

    private func setFrame(_ f: CGRect?) {
        let wasVisible = frame != nil
        frame = f
        if (f != nil) != wasVisible {
            let a = CABasicAnimation(keyPath: "opacity")
            a.fromValue = layer.presentation()?.opacity ?? layer.opacity
            a.toValue = f != nil ? 1 : 0
            a.duration = f != nil ? 0.35 : 0.2
            layer.opacity = f != nil ? 1 : 0
            layer.add(a, forKey: "fade")
        }
        guard let f, abs(amount - drawnAmount) > 0.01 || f != drawnFrame else { return }
        drawnAmount = amount
        drawnFrame = f
        let base = f.maxY - rig.frame.minY - 3
        let x0 = f.minX - rig.frame.minX + 6, w = f.width - 12
        let path = CGMutablePath()
        path.move(to: CGPoint(x: x0, y: base))
        var u: CGFloat = 0
        while u <= 1 {
            path.addLine(to: CGPoint(x: x0 + u * w, y: base + 2 + height(atUnit: u)))
            u += 0.01
        }
        path.addLine(to: CGPoint(x: x0 + w, y: base))
        path.closeSubpath()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        layer.path = amount > 0.02 ? path : nil
        layer.shadowPath = layer.path
        CATransaction.commit()
    }

    /// Superficie del Dock en una x global (para apoyar bolas y muñecos).
    func surfaceY(atX x: CGFloat) -> CGFloat? {
        guard let f = frame, x > f.minX + 8, x < f.maxX - 8 else { return nil }
        return f.maxY - 3 + height(atUnit: (x - f.minX) / f.width) * 0.8
    }
}

// MARK: - Bolas de nieve

/// La vista del montón de bolas: coger una, arrastrarla y soltarla para lanzarla.
final class BallView: HostView {
    var onGrab: ((CGPoint) -> Bool)?
    var onDrag: ((CGPoint) -> Void)?
    var onRelease: ((CGPoint, CGVector) -> Void)?
    private var samples: [(t: CFTimeInterval, p: CGPoint)] = []
    private var dragging = false

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseDown(with event: NSEvent) {
        let p = NSEvent.mouseLocation
        dragging = onGrab?(p) ?? false
        guard dragging else { return }
        samples = [(CACurrentMediaTime(), p)]
        NSCursor.closedHand.set()
    }
    override func mouseDragged(with event: NSEvent) {
        guard dragging else { return }
        let p = NSEvent.mouseLocation
        samples.append((CACurrentMediaTime(), p))
        if samples.count > 16 { samples.removeFirst(samples.count - 16) }
        onDrag?(p)
    }
    override func mouseUp(with event: NSEvent) {
        guard dragging else { return }
        dragging = false
        let p = NSEvent.mouseLocation
        let now = CACurrentMediaTime()
        // Velocidad del lanzamiento: lo que se ha movido el ratón en el último instante.
        var v = CGVector.zero
        if let first = samples.first(where: { now - $0.t < 0.09 }), now - first.t > 0.004 {
            let dt = CGFloat(now - first.t)
            v = CGVector(dx: (p.x - first.p.x) / dt, dy: (p.y - first.p.y) / dt)
        }
        onRelease?(p, v)
        NSCursor.openHand.set()
    }
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach { removeTrackingArea($0) }
        addTrackingArea(NSTrackingArea(rect: bounds, options: [.cursorUpdate, .activeAlways, .inVisibleRect],
                                       owner: self, userInfo: nil))
    }
    override func cursorUpdate(with event: NSEvent) { NSCursor.openHand.set() }
}

/// El montón de bolas que deja la quitanieves abajo a la izquierda. Es lo único,
/// junto con el saludo, que recibe clics.
final class SnowballPile {
    static let maxBalls = 6
    static let size = NSSize(width: 104, height: 92)
    private static let slots: [CGPoint] = [CGPoint(x: 20, y: 17), CGPoint(x: 52, y: 17), CGPoint(x: 84, y: 17),
                                           CGPoint(x: 36, y: 44), CGPoint(x: 68, y: 44), CGPoint(x: 52, y: 71)]
    let view = BallView(frame: NSRect(origin: .zero, size: SnowballPile.size))
    private var window: OverlayWindow?
    private var layers: [CALayer] = []
    private let image = loadSprite("snowball")

    var count: Int = min(SnowballPile.maxBalls, max(0, Prefs.snowballs)) {
        didSet { Prefs.snowballs = count }
    }

    func attach(to rig: ScreenRig) {
        window?.orderOut(nil)
        let frame = CGRect(origin: CGPoint(x: rig.frame.minX + 6, y: rig.frame.minY + 1), size: SnowballPile.size)
        // Al nivel del escritorio (encima de los iconos, debajo de las apps), como los regalos:
        // así no se queda flotando delante de las ventanas al cambiar de escritorio.
        let w = OverlayWindow(frame: frame, level: NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1), host: view)
        w.ignoresMouseEvents = false
        window = w
        layers.forEach { $0.removeFromSuperlayer() }
        layers = []
        layout(animatedFrom: count)
    }

    func hide() { window?.orderOut(nil) }

    /// Coloca las bolas; las que pasan de `animatedFrom` aparecen con un saltito.
    func layout(animatedFrom: Int? = nil) {
        while layers.count > count { layers.removeLast().removeFromSuperlayer() }
        while layers.count < count {
            let i = layers.count
            let l = CALayer()
            l.contents = image
            l.contentsScale = 2
            l.bounds = CGRect(x: 0, y: 0, width: 32, height: 32)
            l.position = SnowballPile.slots[i]
            l.shadowColor = snowShadow
            l.shadowOpacity = 0.3
            l.shadowRadius = 2
            l.shadowOffset = CGSize(width: 0, height: -1)
            view.root.addSublayer(l)
            layers.append(l)
            if let from = animatedFrom, i >= from {
                let pop = CAKeyframeAnimation(keyPath: "transform.scale")
                pop.values = [0, 1.25, 0.9, 1]
                pop.keyTimes = [0, 0.5, 0.8, 1]
                pop.duration = 0.45
                pop.beginTime = CACurrentMediaTime() + Double(i - from) * 0.12
                pop.fillMode = .backwards
                l.add(pop, forKey: "pop")
            }
        }
        if count > 0 { window?.orderFrontRegardless() } else { window?.orderOut(nil) }
    }

    func add(_ n: Int) {
        let before = count
        count = min(SnowballPile.maxBalls, count + n)
        layout(animatedFrom: before)
    }

    /// Coge la bola de arriba del montón. Devuelve su centro en coordenadas globales.
    func takeTop() -> CGPoint? {
        guard count > 0, let w = window else { return nil }
        let slot = SnowballPile.slots[count - 1]
        count -= 1
        layout()
        return CGPoint(x: w.frame.minX + slot.x, y: w.frame.minY + slot.y)
    }
}

// MARK: - Escarcha en las esquinas

/// Escarcha que empaña las esquinas de la pantalla mientras nieva. Al pasar el ratón
/// se limpia como con la mano, y poco a poco vuelve a helarse.
final class Frost {
    static let size: CGFloat = 280
    private static let image: CGImage? = Frost.makeImage()

    private final class Corner {
        let layer = CALayer()
        let mask = CALayer()
        let ctx: CGContext
        let flipX: Bool, flipY: Bool
        var regrow = 0
        init?(flipX: Bool, flipY: Bool) {
            guard let c = CGContext(data: nil, width: Int(Frost.size), height: Int(Frost.size), bitsPerComponent: 8,
                                    bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
            ctx = c
            self.flipX = flipX
            self.flipY = flipY
            ctx.setFillColor(CGColor(gray: 1, alpha: 1))
            ctx.fill(CGRect(x: 0, y: 0, width: Frost.size, height: Frost.size))
        }
    }

    let rig: ScreenRig
    private var corners: [Corner] = []
    private(set) var level: CGFloat = 0
    private var drawnLevel: CGFloat = -1

    init(rig: ScreenRig) {
        self.rig = rig
        let S = Frost.size
        let w = rig.frame.width, h = rig.frame.height
        for (fx, fy) in [(false, false), (true, false), (false, true), (true, true)] {
            guard let c = Corner(flipX: fx, flipY: fy) else { continue }
            c.layer.bounds = CGRect(x: 0, y: 0, width: S, height: S)
            c.layer.position = CGPoint(x: fx ? w - S / 2 : S / 2, y: fy ? h - S / 2 : S / 2)
            c.layer.contents = Frost.image
            c.layer.contentsScale = 2
            c.layer.transform = CATransform3DMakeScale(fx ? -1 : 1, fy ? -1 : 1, 1)
            c.layer.opacity = 0
            c.mask.frame = c.layer.bounds
            c.mask.contents = c.ctx.makeImage()
            c.layer.mask = c.mask
            rig.front.host.root.addSublayer(c.layer)
            corners.append(c)
        }
    }

    func remove() { corners.forEach { $0.layer.removeFromSuperlayer() } }

    func update(dt: CGFloat, snowing: Bool, intensity: Intensity) {
        let target: CGFloat = snowing && Prefs.frost ? [0.35, 0.6, 0.95][intensity.rawValue] : 0
        if !Prefs.frost { level = 0 }
        if level < target { level = min(target, level + dt / 420) } else { level = max(target, level - dt / 300) }
        if abs(level - drawnLevel) > 0.01 {
            drawnLevel = level
            CATransaction.begin()
            CATransaction.setAnimationDuration(1)
            corners.forEach { $0.layer.opacity = Float(level * 0.9) }
            CATransaction.commit()
        }
        // Lo limpiado se vuelve a helar despacio.
        for c in corners where c.regrow > 0 {
            c.regrow -= 1
            c.ctx.setBlendMode(.normal)
            c.ctx.setFillColor(CGColor(gray: 1, alpha: 0.045))
            c.ctx.fill(CGRect(x: 0, y: 0, width: Frost.size, height: Frost.size))
            setMask(c)
        }
    }

    /// El ratón pasa por encima (coordenadas globales).
    func wipe(at p: CGPoint) {
        guard level > 0.06 else { return }
        let l = rig.local(p)
        let S = Frost.size
        for c in corners {
            let x = c.flipX ? rig.frame.width - l.x : l.x
            let y = c.flipY ? rig.frame.height - l.y : l.y
            guard x >= -20, y >= -20, x < S + 20, y < S + 20 else { continue }
            c.ctx.setBlendMode(.clear)
            c.ctx.fillEllipse(in: CGRect(x: x - 22, y: y - 22, width: 44, height: 44))
            c.ctx.setBlendMode(.normal)
            c.regrow = 36
            setMask(c)
        }
    }

    private func setMask(_ c: Corner) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        c.mask.contents = c.ctx.makeImage()
        CATransaction.commit()
    }

    /// Cristales de hielo que nacen en la esquina (0,0) y se van apagando hacia fuera.
    private static func makeImage() -> CGImage? {
        let px = 2
        let S = Frost.size
        guard let ctx = CGContext(data: nil, width: Int(S) * px, height: Int(S) * px, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        ctx.scaleBy(x: CGFloat(px), y: CGFloat(px))
        // Velo blanco de fondo.
        let space = CGColorSpaceCreateDeviceRGB()
        if let g = CGGradient(colorsSpace: space, colors: [CGColor(red: 0.95, green: 0.98, blue: 1, alpha: 0.55),
                                                            CGColor(red: 0.95, green: 0.98, blue: 1, alpha: 0)] as CFArray,
                              locations: [0, 1]) {
            ctx.drawRadialGradient(g, startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: S * 0.9, options: [])
        }
        // Helechos de escarcha.
        ctx.setLineCap(.round)
        func fern(_ p: CGPoint, _ a: CGFloat, _ len: CGFloat, _ depth: Int) {
            guard len > 3 else { return }
            let q = CGPoint(x: p.x + cos(a) * len, y: p.y + sin(a) * len)
            ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: depth == 0 ? 0.5 : 0.35))
            ctx.setLineWidth(depth == 0 ? 1.0 : 0.6)
            ctx.move(to: p); ctx.addLine(to: q); ctx.strokePath()
            guard depth < 2 else { return }
            var t: CGFloat = 0.2
            while t < 0.95 {
                let b = CGPoint(x: p.x + cos(a) * len * t, y: p.y + sin(a) * len * t)
                let side: CGFloat = Int(t * 10) % 2 == 0 ? 1 : -1
                fern(b, a + side * CGFloat.random(in: 0.6...1.0), len * (1 - t) * 0.45, depth + 1)
                t += CGFloat.random(in: 0.12...0.2)
            }
        }
        for _ in 0..<46 {
            let r = CGFloat.random(in: 0...S * 0.5)
            let th = CGFloat.random(in: 0...(.pi / 2))
            fern(CGPoint(x: cos(th) * r, y: sin(th) * r), CGFloat.random(in: -0.3...(.pi / 2 + 0.3)),
                 CGFloat.random(in: 25...90) * (1 - r / S), 0)
        }
        for _ in 0..<700 {
            let r = S * pow(CGFloat.random(in: 0...1), 1.6)
            let th = CGFloat.random(in: 0...(.pi / 2))
            let d = CGFloat.random(in: 0.4...1.6)
            ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.35))
            ctx.fillEllipse(in: CGRect(x: cos(th) * r, y: sin(th) * r, width: d, height: d))
        }
        // Se desvanece hacia fuera.
        ctx.setBlendMode(.destinationIn)
        if let g = CGGradient(colorsSpace: space, colors: [CGColor(gray: 1, alpha: 1), CGColor(gray: 1, alpha: 0.8),
                                                            CGColor(gray: 1, alpha: 0)] as CFArray,
                              locations: [0, 0.45, 1]) {
            ctx.drawRadialGradient(g, startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: S, options: [])
        }
        return ctx.makeImage()
    }
}

// MARK: - Carámbanos bajo la barra de menús

final class MenuBarIcicles {
    private struct Spot { var x: CGFloat; var len: CGFloat; var width: CGFloat; var grown: CGFloat = 1 }
    let rig: ScreenRig
    private let layer = CAShapeLayer()
    private var spots: [Spot] = []
    private(set) var ice: CGFloat = 0
    private var drawnIce: CGFloat = -1
    private var lastDrip: CFTimeInterval = 0
    private let barY: CGFloat
    let enabled: Bool

    init(rig: ScreenRig) {
        self.rig = rig
        barY = rig.screen.visibleFrame.maxY - rig.frame.minY
        enabled = rig.frame.maxY - rig.screen.visibleFrame.maxY > 12
        var x: CGFloat = 14
        while x < rig.frame.width - 14 {
            spots.append(Spot(x: x, len: CGFloat.random(in: 6...24), width: CGFloat.random(in: 3...6)))
            x += CGFloat.random(in: 22...64)
        }
        layer.fillColor = iceColor
        layer.strokeColor = CGColor(red: 1, green: 1, blue: 1, alpha: 0.7)
        layer.lineWidth = 0.5
        layer.shadowColor = CGColor(red: 0.2, green: 0.4, blue: 0.7, alpha: 1)
        layer.shadowOpacity = 0.3
        layer.shadowRadius = 1.5
        layer.shadowOffset = CGSize(width: 0, height: -1)
        layer.contentsScale = rig.screen.backingScaleFactor
        if enabled { rig.front.host.root.addSublayer(layer) }
    }

    func remove() { layer.removeFromSuperlayer() }

    func update(dt: CGFloat, snowing: Bool, melting: CGFloat = 1) {
        guard enabled else { return }
        ice = !Prefs.icicles ? 0 : snowing ? min(1, ice + dt / 540) : max(0, ice - dt * melting / 900)
        var regrowing = false
        for i in spots.indices where spots[i].grown < 1 {
            spots[i].grown = min(1, spots[i].grown + dt / 150)
            regrowing = true
        }
        if abs(ice - drawnIce) > 0.015 || regrowing || (ice == 0 && drawnIce > 0) { redraw() }
        // Al derretirse, gotean.
        let now = CACurrentMediaTime()
        if !snowing && ice > 0.15 && now - lastDrip > 1.6, let s = spots.randomElement() {
            lastDrip = now
            drip(from: CGPoint(x: s.x, y: barY - s.len * ice * s.grown))
        }
    }

    private func redraw() {
        drawnIce = ice
        let path = CGMutablePath()
        for s in spots {
            let len = s.len * ice * s.grown
            if len > 1.5 { addIcicle(path, x: s.x, y: barY + 1, length: len, width: s.width) }
        }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        layer.path = path
        CATransaction.commit()
    }

    /// El cursor toca un carámbano: se parte y cae.
    func touch(_ p: CGPoint) {
        guard enabled, ice > 0.2 else { return }
        let l = rig.local(p)
        guard l.y < barY + 2, l.y > barY - 30 else { return }
        for i in spots.indices {
            let s = spots[i]
            let len = s.len * ice * s.grown
            guard len > 5, abs(l.x - s.x) < s.width / 2 + 3, l.y > barY - len - 2 else { continue }
            spots[i].grown = 0
            redraw()
            fall(x: s.x, length: len, width: s.width)
            return
        }
    }

    private func fall(x: CGFloat, length: CGFloat, width: CGFloat) {
        let shard = CAShapeLayer()
        let path = CGMutablePath()
        addIcicle(path, x: 0, y: length / 2, length: length, width: width)
        shard.path = path
        shard.fillColor = iceColor
        shard.position = CGPoint(x: x, y: barY - length / 2)
        rig.front.host.root.addSublayer(shard)
        let floor: CGFloat = 6
        let h = shard.position.y - floor
        let t = CFTimeInterval(sqrt(2 * max(h, 1) / 1400))
        Sounds.shared.play("tink", volume: 0.4, pan: Sounds.pan(x: x, width: rig.frame.width))
        CATransaction.begin()
        CATransaction.setCompletionBlock { [weak self] in
            shard.removeFromSuperlayer()
            JingleBells.play(volume: 0.55, pan: Sounds.pan(x: x, width: self?.rig.frame.width ?? 1))
        }
        let drop = CABasicAnimation(keyPath: "position.y")
        drop.fromValue = shard.position.y
        drop.toValue = floor
        drop.duration = t
        drop.timingFunction = CAMediaTimingFunction(controlPoints: 0.5, 0, 1, 1)
        let spin = CABasicAnimation(keyPath: "transform.rotation.z")
        spin.toValue = CGFloat.random(in: -1.2...1.2)
        spin.duration = t
        shard.position.y = floor
        shard.add(drop, forKey: "drop")
        shard.add(spin, forKey: "spin")
        CATransaction.commit()
    }

    private func drip(from p: CGPoint) {
        let d = CALayer()
        d.bounds = CGRect(x: 0, y: 0, width: 2.4, height: 3.4)
        d.cornerRadius = 1.2
        d.backgroundColor = CGColor(red: 0.75, green: 0.88, blue: 1, alpha: 0.9)
        d.position = p
        rig.front.host.root.addSublayer(d)
        let t = CFTimeInterval(sqrt(2 * max(p.y, 1) / 1400))
        CATransaction.begin()
        CATransaction.setCompletionBlock { d.removeFromSuperlayer() }
        let a = CABasicAnimation(keyPath: "position.y")
        a.fromValue = p.y
        a.toValue = 2
        a.duration = t
        a.timingFunction = CAMediaTimingFunction(name: .easeIn)
        d.position.y = 2
        d.add(a, forKey: "drip")
        CATransaction.commit()
    }
}

// MARK: - Bienvenida

/// Panel que no roba el foco pero sí acepta clics en sus botones.
final class BubblePanel: NSPanel {
    override var canBecomeKey: Bool { true }
}

/// Unas burbujas cortas la primera vez, porque casi todo se hace tocando la nieve.
final class Welcome: NSObject {
    private struct Step { let text: String; let anchor: (ScreenRig) -> CGPoint }
    private var steps: [Step] = []
    private var index = 0
    private var panel: BubblePanel?
    private var rig: ScreenRig?
    var statusFrame: () -> CGRect? = { nil }
    var onFinish: (() -> Void)?

    private func buildSteps() {
        if spanishUI { steps = [
            Step(text: "¡Hola! Soy Copito. Aquí casi todo se hace tocando la nieve, sin menús. Te lo enseño en un momento.",
                 anchor: { CGPoint(x: $0.frame.midX, y: $0.frame.midY + 60) }),
            Step(text: "Cuando se llena la nieve del suelo pasa un quitanieves y deja bolas abajo a la izquierda. Arrastra una y suéltala despacio para empezar un muñeco; pon otra encima, y otra más. Si la lanzas con fuerza, revienta contra las ventanas.",
                 anchor: { CGPoint(x: $0.frame.minX + 250, y: $0.frame.minY + 170) }),
            Step(text: "Doble clic en la nieve de abajo del todo planta un árbol. Cada clic en el árbol le pone más adornos.",
                 anchor: { CGPoint(x: $0.frame.midX, y: $0.frame.minY + 170) }),
            Step(text: "Clic derecho en un muñeco o un árbol y viene un elfo a llevárselo. Si mueves una ventana, su nieve se cae. Pasa el ratón por las esquinas heladas para limpiarlas, o por los carámbanos para romperlos.",
                 anchor: { CGPoint(x: $0.frame.midX, y: $0.frame.midY) }),
            Step(text: "En el copo de la barra de menús están los ajustes. Copito se para solo en videollamadas y presentaciones, y en Adviento aparece un regalo cada día abajo a la izquierda: haz clic para abrirlo o arrástralo a donde quieras. ¡Feliz Navidad!",
                 anchor: { _ in CGPoint.zero }),
        ] } else { steps = [
            Step(text: "Hi! I'm Copito. Almost everything here works by touching the snow, no menus needed. Let me show you around.",
                 anchor: { CGPoint(x: $0.frame.midX, y: $0.frame.midY + 60) }),
            Step(text: "When the snow on the ground fills up, a snowplow comes by and leaves snowballs in the bottom-left corner. Drag one and let go gently to start a snowman, then stack another on top, and one more. Throw one hard and it splats against your windows.",
                 anchor: { CGPoint(x: $0.frame.minX + 250, y: $0.frame.minY + 170) }),
            Step(text: "Double-click the snow along the very bottom to plant a tree. Each click on the tree adds more decorations.",
                 anchor: { CGPoint(x: $0.frame.midX, y: $0.frame.minY + 170) }),
            Step(text: "Right-click a snowman or a tree and an elf comes to take it away. Move a window and its snow falls off. Run the pointer over the frosty corners to wipe them, or over the icicles to snap them.",
                 anchor: { CGPoint(x: $0.frame.midX, y: $0.frame.midY) }),
            Step(text: "Settings live in the snowflake in the menu bar. Copito pauses by itself during video calls and presentations, and during Advent a new present appears every day in the bottom-left corner: click to open it, or drag the pile wherever you like. Merry Christmas!",
                 anchor: { _ in CGPoint.zero }),
        ] }
    }

    func start(on rig: ScreenRig) {
        buildSteps()
        self.rig = rig
        index = 0
        showStep()
    }

    /// Una sola burbuja junto al copo (por ejemplo, "Copito se ha actualizado").
    func announce(_ text: String, on rig: ScreenRig) {
        steps = [Step(text: text, anchor: { _ in CGPoint.zero })]
        self.rig = rig
        index = 0
        showStep()
    }

    private func showStep() {
        panel?.orderOut(nil)
        guard let rig, index < steps.count else { finish(); return }
        let step = steps[index]
        let width: CGFloat = 330
        let label = NSTextField(wrappingLabelWithString: step.text)
        label.font = NSFont.systemFont(ofSize: 13)
        label.preferredMaxLayoutWidth = width - 32
        let textH = ceil(label.fittingSize.height)
        let height = textH + 70
        let panel = BubblePanel(contentRect: NSRect(x: 0, y: 0, width: width, height: height),
                                styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.level = .statusBar
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary]
        let bg = NSVisualEffectView(frame: NSRect(x: 0, y: 0, width: width, height: height))
        bg.material = .popover
        bg.blendingMode = .behindWindow
        bg.state = .active
        bg.wantsLayer = true
        bg.layer?.cornerRadius = 14
        bg.layer?.masksToBounds = true
        label.frame = NSRect(x: 16, y: height - 16 - textH, width: width - 32, height: textH)
        bg.addSubview(label)
        let counter = NSTextField(labelWithString: L("\(index + 1) de \(steps.count)  ❄", "\(index + 1) of \(steps.count)  ❄"))
        counter.font = NSFont.systemFont(ofSize: 11)
        counter.textColor = .secondaryLabelColor
        counter.frame = NSRect(x: 16, y: 18, width: 100, height: 16)
        if steps.count > 1 { bg.addSubview(counter) }
        let last = index == steps.count - 1
        let next = NSButton(title: last ? L("¡A nevar!", "Let it snow!") : L("Siguiente", "Next"), target: self, action: #selector(nextStep))
        next.bezelStyle = .rounded
        next.keyEquivalent = "\r"
        next.sizeToFit()
        next.frame.origin = CGPoint(x: width - 14 - next.frame.width, y: 10)
        bg.addSubview(next)
        if !last {
            let skip = NSButton(title: L("Saltar", "Skip"), target: self, action: #selector(skipAll))
            skip.bezelStyle = .rounded
            skip.sizeToFit()
            skip.frame.origin = CGPoint(x: next.frame.minX - 6 - skip.frame.width, y: 10)
            bg.addSubview(skip)
        }
        panel.contentView = bg
        var p = step.anchor(rig)
        if last, let f = statusFrame() { p = CGPoint(x: f.midX, y: f.minY - 12 - height / 2) }
        let vis = rig.screen.visibleFrame
        let origin = CGPoint(x: min(max(vis.minX + 10, p.x - width / 2), vis.maxX - width - 10),
                             y: min(max(vis.minY + 10, p.y - height / 2), vis.maxY - height - 10))
        panel.setFrameOrigin(origin)
        panel.alphaValue = 0
        panel.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { $0.duration = 0.25; panel.animator().alphaValue = 1 }
        self.panel = panel
        Sounds.shared.play("chime", volume: 0.25)
    }

    @objc private func nextStep() { index += 1; showStep() }
    @objc private func skipAll() { finish() }

    private func finish() {
        panel?.orderOut(nil)
        panel = nil
        Prefs.welcomeDone = true
        onFinish?()
    }
}

// MARK: - Calendario de Adviento

enum AdventGift { case santa, starfall, elf }

struct AdventDay {
    let title: String
    let body: String
    let isReading: Bool
    let url: String?
    let gift: AdventGift?
}

/// One Advent day for each day from December 1 to 24. Readings are from the King James
/// Version (public domain); the stories are told in our own words.
let adventDaysEN: [AdventDay] = [
    AdventDay(title: "The first Advent wreath",
              body: "In 1839, at a home for poor boys in Hamburg, pastor Johann Hinrich Wichern hung candles on an old cartwheel so the children would stop asking how long it was until Christmas: a small candle for every weekday and a big one for every Sunday. That wheel became the Advent wreath we light today.",
              isReading: false, url: "https://en.wikipedia.org/wiki/Advent_wreath", gift: nil),
    AdventDay(title: "Isaiah 9:2",
              body: "The people that walked in darkness have seen a great light: they that dwell in the land of the shadow of death, upon them hath the light shined.",
              isReading: true, url: "https://www.bible.com/bible/1/ISA.9.KJV", gift: nil),
    AdventDay(title: "The first nativity scene",
              body: "On Christmas Eve 1223, Saint Francis of Assisi set up a manger with a real ox and donkey in a cave at Greccio, in Italy, so the villagers could see with their own eyes how Jesus was born. Every nativity scene we put up at home comes from that night.",
              isReading: false, url: "https://en.wikipedia.org/wiki/Nativity_scene", gift: .elf),
    AdventDay(title: "Luke 1:30-31",
              body: "And the angel said unto her, Fear not, Mary: for thou hast found favour with God. And, behold, thou shalt conceive in thy womb, and bring forth a son, and shalt call his name JESUS.",
              isReading: true, url: "https://www.bible.com/bible/1/LUK.1.KJV", gift: nil),
    AdventDay(title: "Yes, Virginia",
              body: "In 1897, eight-year-old Virginia O'Hanlon wrote to The Sun in New York to ask whether Santa Claus was real. Journalist Francis Church answered her in an editorial about the things we cannot see that are real all the same: love, generosity, faith. It is said to be the most reprinted editorial in the history of English-language newspapers.",
              isReading: false, url: "https://en.wikipedia.org/wiki/Yes,_Virginia,_there_is_a_Santa_Claus", gift: nil),
    AdventDay(title: "Saint Nicholas",
              body: "Today is the feast of Saint Nicholas, a fourth-century bishop of Myra. Tradition says he secretly left bags of gold at a poor man's house so his three daughters could marry. Santa Claus grew out of this saint who gave without being seen. Keep an eye on the sky…",
              isReading: false, url: "https://en.wikipedia.org/wiki/Saint_Nicholas", gift: .santa),
    AdventDay(title: "Micah 5:2",
              body: "But thou, Bethlehem Ephratah, though thou be little among the thousands of Judah, yet out of thee shall he come forth unto me that is to be ruler in Israel; whose goings forth have been from of old, from everlasting.",
              isReading: true, url: "https://www.bible.com/bible/1/MIC.5.KJV", gift: nil),
    AdventDay(title: "The Immaculate Conception",
              body: "Today the Church celebrates the Immaculate Conception of Mary, defined as dogma by Pope Pius IX in 1854. To celebrate, stars are falling tonight.",
              isReading: false, url: "https://en.wikipedia.org/wiki/Feast_of_the_Immaculate_Conception", gift: .starfall),
    AdventDay(title: "Luke 1:37-38",
              body: "For with God nothing shall be impossible. And Mary said, Behold the handmaid of the Lord; be it unto me according to thy word.",
              isReading: true, url: "https://www.bible.com/bible/1/LUK.1.KJV", gift: nil),
    AdventDay(title: "Gifts by parachute",
              body: "Every December since 1952, military planes fly over remote Pacific islands and drop boxes of food, clothes, tools and toys by parachute. It began when an aircrew saw islanders waving at them and dropped whatever they had on board. It is the longest-running humanitarian airlift in the world.",
              isReading: false, url: "https://en.wikipedia.org/wiki/Operation_Christmas_Drop", gift: nil),
    AdventDay(title: "John 1:5",
              body: "And the light shineth in darkness; and the darkness comprehended it not.",
              isReading: true, url: "https://www.bible.com/bible/1/JHN.1.KJV", gift: .elf),
    AdventDay(title: "Our Lady of Guadalupe",
              body: "According to tradition, in December 1531 the Virgin Mary appeared on the hill of Tepeyac, in Mexico, to an indigenous man named Juan Diego, and her image was left on his cloak. Today millions of pilgrims visit her basilica.",
              isReading: false, url: "https://en.wikipedia.org/wiki/Our_Lady_of_Guadalupe", gift: nil),
    AdventDay(title: "Saint Lucy",
              body: "In Sweden, on the morning of Saint Lucy's Day, the eldest daughter wakes the family dressed in white, wearing a crown of candles, singing and carrying saffron buns. Lucy means light, and she comes in the darkest days of the year.",
              isReading: false, url: "https://en.wikipedia.org/wiki/Saint_Lucy%27s_Day", gift: .starfall),
    AdventDay(title: "Saint John of the Cross",
              body: "Today is the feast of Saint John of the Cross. Among his Christmas verses is a tiny one, here in a loose translation: \u{201C}The Virgin, bearing / the Word of God, / comes down the road: / if only you would take her in!\u{201D}",
              isReading: false, url: "https://en.wikipedia.org/wiki/John_of_the_Cross", gift: nil),
    AdventDay(title: "Matthew 1:20-21",
              body: "Joseph, thou son of David, fear not to take unto thee Mary thy wife: for that which is conceived in her is of the Holy Ghost. And she shall bring forth a son, and thou shalt call his name JESUS: for he shall save his people from their sins.",
              isReading: true, url: "https://www.bible.com/bible/1/MAT.1.KJV", gift: nil),
    AdventDay(title: "Las Posadas",
              body: "From December 16 to 24, in Mexico and other countries, neighbors go from house to house singing, remembering Joseph and Mary looking for a place to spend the night. At first they are turned away, until one door opens and it all ends in a party.",
              isReading: false, url: "https://en.wikipedia.org/wiki/Las_Posadas", gift: nil),
    AdventDay(title: "The workers' tree",
              body: "In the middle of the Great Depression, in 1931, the workers building Rockefeller Center in New York pooled their money and put up a small fir tree on the site, decorated with handmade garlands, on the day they got paid. That was the start of the city's most famous Christmas tree.",
              isReading: false, url: "https://en.wikipedia.org/wiki/Rockefeller_Center_Christmas_Tree", gift: .elf),
    AdventDay(title: "Luke 1:46-47",
              body: "And Mary said, My soul doth magnify the Lord, And my spirit hath rejoiced in God my Saviour.",
              isReading: true, url: "https://www.bible.com/bible/1/LUK.1.KJV", gift: nil),
    AdventDay(title: "From the Moon",
              body: "On Christmas Eve 1968, the three Apollo 8 astronauts became the first people to orbit the Moon. From there, live on television, they took turns reading the opening of Genesis and wished goodnight to \u{201C}all of you on the good Earth.\u{201D} It was one of the most watched broadcasts in history.",
              isReading: false, url: "https://en.wikipedia.org/wiki/Apollo_8_Genesis_reading", gift: .starfall),
    AdventDay(title: "Luke 1:78-79",
              body: "Through the tender mercy of our God; whereby the dayspring from on high hath visited us, To give light to them that sit in darkness and in the shadow of death, to guide our feet into the way of peace.",
              isReading: true, url: "https://www.bible.com/bible/1/LUK.1.KJV", gift: nil),
    AdventDay(title: "The first Christmas lights",
              body: "In 1882, Edward Johnson, a partner of Thomas Edison, lit the first Christmas tree with electric lights at his home in New York: eighty red, white and blue bulbs, wired by hand. Until then, trees were lit with candles.",
              isReading: false, url: "https://en.wikipedia.org/wiki/Christmas_lights", gift: nil),
    AdventDay(title: "Silent Night",
              body: "On Christmas Eve 1818, in the church of Oberndorf, an Austrian village, the priest Joseph Mohr and the schoolteacher Franz Gruber first sang a new carol with only a guitar. Today it is sung in hundreds of languages.",
              isReading: false, url: "https://en.wikipedia.org/wiki/Silent_Night", gift: nil),
    AdventDay(title: "Matthew 1:23",
              body: "Behold, a virgin shall be with child, and shall bring forth a son, and they shall call his name Emmanuel, which being interpreted is, God with us.",
              isReading: true, url: "https://www.bible.com/bible/1/MAT.1.KJV", gift: .elf),
    AdventDay(title: "Christmas Eve · Luke 2:10-11",
              body: "And the angel said unto them, Fear not: for, behold, I bring you good tidings of great joy, which shall be to all people. For unto you is born this day in the city of David a Saviour, which is Christ the Lord.",
              isReading: true, url: "https://www.bible.com/bible/1/LUK.2.KJV", gift: .santa),
]

let adventDaysES: [AdventDay] = [
    AdventDay(title: "La primera corona de Adviento",
              body: "En 1839, en un hogar para chicos pobres de Hamburgo, el pastor Johann Hinrich Wichern colgó una rueda de carro con velas para que los niños dejaran de preguntar cuánto faltaba para Navidad: una vela pequeña por cada día y una grande cada domingo. De ahí viene la corona que hoy encendemos.",
              isReading: false, url: "https://es.wikipedia.org/w/index.php?search=Corona+de+Adviento", gift: nil),
    AdventDay(title: "Isaías 9, 2",
              body: "El pueblo que andaba en tinieblas vió gran luz: los que moraban en tierra de sombra de muerte, luz resplandeció sobre ellos.",
              isReading: true, url: "https://www.bible.com/bible/147/ISA.9.RVES", gift: nil),
    AdventDay(title: "El primer belén",
              body: "En la Nochebuena de 1223, san Francisco de Asís montó en una cueva de Greccio, en Italia, un pesebre con un buey y un asno de verdad, para que la gente del pueblo pudiera ver con sus ojos cómo nació Jesús. Es el origen de los belenes que ponemos en casa.",
              isReading: false, url: "https://es.wikipedia.org/w/index.php?search=Belén+de+Greccio", gift: .elf),
    AdventDay(title: "Lucas 1, 30-31",
              body: "Entonces el ángel le dijo: María, no temas, porque has hallado gracia cerca de Dios. Y he aquí, concebirás en tu seno, y parirás un hijo, y llamarás su nombre JESUS.",
              isReading: true, url: "https://www.bible.com/bible/147/LUK.1.RVES", gift: nil),
    AdventDay(title: "Sí, Virginia",
              body: "En 1897, una niña de ocho años, Virginia O'Hanlon, escribió al periódico The Sun de Nueva York para preguntar si Papá Noel existía. El periodista Francis Church le contestó con un editorial sobre las cosas que no se ven y existen: el amor, la generosidad, la fe. Sigue siendo el editorial más reimpreso de la historia de la prensa en inglés.",
              isReading: false, url: "https://es.wikipedia.org/w/index.php?search=Yes,+Virginia,+there+is+a+Santa+Claus", gift: nil),
    AdventDay(title: "San Nicolás",
              body: "Hoy es san Nicolás, obispo de Mira en el siglo IV. Cuenta la tradición que, a escondidas, dejó bolsas de oro en casa de un hombre pobre para que sus tres hijas pudieran casarse. De ese santo que regalaba sin que lo vieran nace la figura de Santa Claus. Mira hacia arriba…",
              isReading: false, url: "https://es.wikipedia.org/w/index.php?search=Nicolás+de+Bari", gift: .santa),
    AdventDay(title: "Miqueas 5, 2",
              body: "Mas tú, Beth-lehem Ephrata, pequeña para ser en los millares de Judá, de ti me saldrá el que será Señor en Israel.",
              isReading: true, url: "https://www.bible.com/bible/147/MIC.5.RVES", gift: nil),
    AdventDay(title: "La Inmaculada",
              body: "Hoy la Iglesia celebra la Inmaculada Concepción de María, proclamada dogma por Pío IX en 1854 y patrona de España. Para celebrarlo, esta noche caen estrellas.",
              isReading: false, url: "https://es.wikipedia.org/w/index.php?search=Inmaculada+Concepción", gift: .starfall),
    AdventDay(title: "Lucas 1, 37-38",
              body: "Porque ninguna cosa es imposible para Dios. Entonces María dijo: He aquí la sierva del Señor; hágase á mí conforme á tu palabra.",
              isReading: true, url: "https://www.bible.com/bible/147/LUK.1.RVES", gift: nil),
    AdventDay(title: "Regalos en paracaídas",
              body: "Desde 1952, cada diciembre unos aviones militares sobrevuelan islas remotas del Pacífico y lanzan en paracaídas cajas con comida, ropa, herramientas y juguetes. Empezó cuando una tripulación vio a gente saludando desde una isla y les tiró lo que llevaba a bordo. Es la operación humanitaria aérea más antigua que sigue en marcha.",
              isReading: false, url: "https://es.wikipedia.org/w/index.php?search=Operation+Christmas+Drop", gift: nil),
    AdventDay(title: "Juan 1, 5",
              body: "Y la luz en las tinieblas resplandece; mas las tinieblas no la comprendieron.",
              isReading: true, url: "https://www.bible.com/bible/147/JHN.1.RVES", gift: .elf),
    AdventDay(title: "Nuestra Señora de Guadalupe",
              body: "Según la tradición, en diciembre de 1531 la Virgen se apareció en el cerro del Tepeyac, en México, a un indígena llamado Juan Diego, y su imagen quedó en la tilma del indio. Hoy millones de personas peregrinan a su basílica.",
              isReading: false, url: "https://es.wikipedia.org/w/index.php?search=Virgen+de+Guadalupe", gift: nil),
    AdventDay(title: "Santa Lucía",
              body: "En Suecia, en la mañana de Santa Lucía, la hija mayor despierta a la familia vestida de blanco, con una corona de velas en la cabeza, cantando y con bollos de azafrán. Lucía significa luz, y llega en los días más oscuros del año.",
              isReading: false, url: "https://es.wikipedia.org/w/index.php?search=Santa+Lucía+Suecia", gift: .starfall),
    AdventDay(title: "San Juan de la Cruz",
              body: "Hoy es san Juan de la Cruz. Entre sus versos de Navidad hay uno muy corto: «Del Verbo divino / la Virgen preñada / viene de camino: / ¡si le dais posada!».",
              isReading: false, url: "https://es.wikipedia.org/w/index.php?search=Juan+de+la+Cruz", gift: nil),
    AdventDay(title: "Mateo 1, 20-21",
              body: "José, hijo de David, no temas de recibir á María tu mujer, porque lo que en ella es engendrado, del Espíritu Santo es. Y parirá un hijo, y llamarás su nombre JESUS, porque él salvará á su pueblo de sus pecados.",
              isReading: true, url: "https://www.bible.com/bible/147/MAT.1.RVES", gift: nil),
    AdventDay(title: "Las posadas",
              body: "Del 16 al 24 de diciembre, en México y otros países, los vecinos recorren las casas cantando y recordando a José y María buscando sitio donde pasar la noche. Primero les dicen que no, hasta que una puerta se abre y todo acaba en fiesta.",
              isReading: false, url: "https://es.wikipedia.org/w/index.php?search=Posadas+navideñas", gift: nil),
    AdventDay(title: "El árbol de los obreros",
              body: "En plena Gran Depresión, en 1931, los obreros que construían el Rockefeller Center de Nueva York juntaron dinero y montaron un pequeño abeto en la obra, adornado con guirnaldas hechas a mano, el día que cobraban. Así empezó el árbol de Navidad más famoso de la ciudad.",
              isReading: false, url: "https://es.wikipedia.org/w/index.php?search=Árbol+de+Navidad+del+Rockefeller+Center", gift: .elf),
    AdventDay(title: "Lucas 1, 46-47",
              body: "Entonces María dijo: engrandece mi alma al Señor; Y mi espíritu se alegró en Dios mi Salvador.",
              isReading: true, url: "https://www.bible.com/bible/147/LUK.1.RVES", gift: nil),
    AdventDay(title: "Desde la Luna",
              body: "En la Nochebuena de 1968, los tres astronautas del Apolo 8 fueron los primeros en dar vueltas a la Luna. Desde allí, en directo, leyeron por turnos el principio del Génesis y desearon buenas noches a «todos los que estáis en la buena Tierra». Fue una de las emisiones más vistas de la historia.",
              isReading: false, url: "https://es.wikipedia.org/w/index.php?search=Apolo+8", gift: .starfall),
    AdventDay(title: "Lucas 1, 78-79",
              body: "Por las entrañas de misericordia de nuestro Dios, Con que nos visitó de lo alto el Oriente, para dar luz á los que habitan en tinieblas y en sombra de muerte; para encaminar nuestros pies por camino de paz.",
              isReading: true, url: "https://www.bible.com/bible/147/LUK.1.RVES", gift: nil),
    AdventDay(title: "Las primeras luces del árbol",
              body: "En 1882, Edward Johnson, socio de Edison, encendió en su casa de Nueva York el primer árbol con luces eléctricas: ochenta bombillas rojas, blancas y azules, conectadas a mano una a una. Hasta entonces los árboles se iluminaban con velas.",
              isReading: false, url: "https://es.wikipedia.org/w/index.php?search=Edward+Hibberd+Johnson", gift: nil),
    AdventDay(title: "Noche de paz",
              body: "La Nochebuena de 1818, en la iglesia de un pueblo austríaco, Oberndorf, el cura Joseph Mohr y el maestro Franz Gruber estrenaron un villancico acompañado solo con guitarra. Hoy se canta en cientos de idiomas.",
              isReading: false, url: "https://es.wikipedia.org/w/index.php?search=Noche+de+paz", gift: nil),
    AdventDay(title: "Mateo 1, 23",
              body: "He aquí la virgen concebirá y parirá un hijo, Y llamarás su nombre Emmanuel, que declarado, es: Con nosotros Dios.",
              isReading: true, url: "https://www.bible.com/bible/147/MAT.1.RVES", gift: .elf),
    AdventDay(title: "Nochebuena · Lucas 2, 10-11",
              body: "Mas el ángel les dijo: No temáis; porque he aquí os doy nuevas de gran gozo, que será para todo el pueblo: Que os ha nacido hoy, en la ciudad de David, un Salvador, que es CRISTO el Señor.",
              isReading: true, url: "https://www.bible.com/bible/147/LUK.2.RVES", gift: .santa),
]

var adventDays: [AdventDay] { spanishUI ? adventDaysES : adventDaysEN }

/// Día de Adviento de hoy (1…24), o nil fuera de esas fechas.
func adventDayNumber(_ date: Date = copitoToday()) -> Int? {
    let c = Calendar.current.dateComponents([.month, .day], from: date)
    guard c.month == 12, let d = c.day, (1...24).contains(d) else { return nil }
    return d
}

// MARK: - Copito, la mascota

/// Las trastadas de la primera versión: todas reutilizan mecánicas que ya existen.
enum MischiefKind: String, CaseIterable {
    case snowmen, trees, storm, message, chaos

    var line: String {
        switch self {
        case .snowmen: return L("¡Te he hecho unos amigos mientras dormías!", "I made you some friends while you were asleep!")
        case .trees: return L("Esta noche he plantado un bosque. Bueno, casi.", "I planted a forest last night. Well, almost.")
        case .storm: return L("Igual me he pasado un poco con la nieve…", "I may have overdone the snow a little…")
        case .message: return L("Te he dejado una nota. ¡No te enfades!", "I left you a note. Don't be mad!")
        case .chaos: return L("Esta noche se me ha ido un poquito de las manos…", "Things got a tiny bit out of hand last night…")
        }
    }
}

/// Mensajes que Copito escribe en la nieve.
var mischiefMessages: [String] {
    [L("Copito estuvo aquí", "Copito was here"), L("Más plátanos, por favor", "More bananas, please"),
     L("Hoy mando yo", "I'm in charge today"), L("¡Feliz Navidad, humano!", "Merry Christmas, human!")]
}

/// El pequeño gorila blanco con gorro. Vive a ras de escritorio (por encima de los iconos,
/// por debajo de las ventanas): entra andando sobre los nudillos, se sienta y saluda.
final class CopitoMascot {
    private var window: OverlayWindow?
    private var view: DragClickView?
    private let body = CALayer()
    private var walkTimer: Timer?
    private var card: BubblePanel?
    var onClick: (() -> Void)?
    private(set) var visible = false

    private var size: CGSize { CGSize(width: 64 * Prefs.artScale, height: 64 * Prefs.artScale) }

    /// Tiempos de cada fotograma (de animations.json del diseño v2): el parpadeo es rápido
    /// y la pausa sentado, larga.
    private static let timings: [String: [CFTimeInterval]] = [
        "copito_walk": [0.14, 0.14, 0.14, 0.14, 0.14, 0.14],
        "copito_sit": [1.6, 0.1, 0.12, 0.1, 0.6, 0.6],
        "copito_wave": [0.65, 0.14, 0.2, 0.2, 0.2, 0.14],
    ]

    private func play(_ base: String, frameTime: CFTimeInterval = 0.14, repeats: Bool = true) {
        let images = spriteFrames(base).compactMap(loadSprite)
        guard let first = images.first else { return }
        body.removeAnimation(forKey: "frames")
        body.contents = repeats ? first : images.first
        guard images.count > 1 else { return }
        var times = CopitoMascot.timings[base] ?? []
        if times.count != images.count { times = Array(repeating: frameTime, count: images.count) }
        let total = times.reduce(0, +)
        var acc: CFTimeInterval = 0
        var keys: [NSNumber] = []
        for t in times { keys.append(NSNumber(value: acc / total)); acc += t }
        keys.append(1)
        let a = CAKeyframeAnimation(keyPath: "contents")
        a.values = images
        a.calculationMode = .discrete
        a.duration = total
        a.keyTimes = keys
        a.repeatCount = repeats ? .infinity : 1
        body.add(a, forKey: "frames")
    }

    private func makeWindow(at origin: CGPoint) {
        if window != nil { return }
        let v = DragClickView(frame: NSRect(origin: .zero, size: size))
        let w = OverlayWindow(frame: CGRect(origin: origin, size: size),
                              level: NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1), host: v)
        w.ignoresMouseEvents = false
        body.frame = v.root.bounds
        body.contentsScale = 2
        body.contentsGravity = .resizeAspect
        v.root.addSublayer(body)
        v.onClick = { [weak self] _ in self?.onClick?() }
        v.onMoved = { o in Prefs.d.set(Double(o.x), forKey: "copitoX") }
        window = w
        view = v
    }

    private func groundY(_ rig: ScreenRig) -> CGFloat { rig.screen.visibleFrame.minY + 2 }

    /// Ya está sentado en su sitio (al abrir la app el mismo día de la trastada).
    func sit(on rig: ScreenRig, atX x: CGFloat) {
        makeWindow(at: CGPoint(x: x, y: groundY(rig)))
        window?.setFrameOrigin(CGPoint(x: x, y: groundY(rig)))
        body.transform = CATransform3DIdentity
        play("copito_sit", frameTime: 1.4)
        window?.orderFrontRegardless()
        visible = true
    }

    /// Entra andando desde el borde izquierdo hasta x y se sienta.
    func walkIn(on rig: ScreenRig, toX x: CGFloat) {
        let y = groundY(rig)
        let startX = rig.frame.minX - size.width
        makeWindow(at: CGPoint(x: startX, y: y))
        window?.setFrameOrigin(CGPoint(x: startX, y: y))
        window?.orderFrontRegardless()
        visible = true
        walk(from: startX, to: x, y: y) { [weak self] in
            self?.play("copito_sit", frameTime: 1.4)
            Sounds.shared.play("fluff", volume: 0.3)
        }
    }

    /// Se va andando por el borde más cercano.
    func walkOut(on rig: ScreenRig) {
        guard let w = window, visible else { return }
        closeCard()
        let x = w.frame.minX
        let toLeft = x - rig.frame.minX < rig.frame.maxX - x
        let end = toLeft ? rig.frame.minX - size.width - 10 : rig.frame.maxX + 10
        walk(from: x, to: end, y: w.frame.minY) { [weak self] in self?.hide(); self?.window = nil; self?.view = nil }
    }

    private func walk(from x0: CGFloat, to x1: CGFloat, y: CGFloat, done: @escaping () -> Void) {
        walkTimer?.invalidate()
        body.transform = x1 >= x0 ? CATransform3DIdentity : CATransform3DMakeScale(-1, 1, 1)
        play("copito_walk", frameTime: 0.11)
        let duration = max(1.0, Double(abs(x1 - x0)) / 110)
        let start = CACurrentMediaTime()
        let t = Timer(timeInterval: 1.0 / 30, repeats: true) { [weak self] timer in
            guard let self, let w = self.window else { timer.invalidate(); return }
            let f = min(1, (CACurrentMediaTime() - start) / duration)
            w.setFrameOrigin(CGPoint(x: x0 + (x1 - x0) * CGFloat(f), y: y))
            if f >= 1 {
                timer.invalidate()
                self.body.transform = CATransform3DIdentity
                done()
            }
        }
        RunLoop.main.add(t, forMode: .common)
        walkTimer = t
    }

    func wave() {
        play("copito_wave", repeats: false)
        Sounds.shared.play("pop", volume: 0.3)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.53) { [weak self] in self?.play("copito_sit", frameTime: 1.4) }
    }

    func hide() {
        walkTimer?.invalidate()
        closeCard()
        window?.orderOut(nil)
        visible = false
    }

    // MARK: Tarjeta

    func closeCard() { card?.orderOut(nil); card = nil }

    /// Tarjetita sobre Copito: su frase, quién era Copito de Nieve y deshacer.
    func showCard(text: String, canUndo: Bool, undo: @escaping () -> Void) {
        closeCard()
        guard let w = window else { return }
        let width: CGFloat = 300
        let label = NSTextField(wrappingLabelWithString: text)
        label.font = NSFont.systemFont(ofSize: 13, weight: .medium)
        label.preferredMaxLayoutWidth = width - 32
        let textH = ceil(label.fittingSize.height)
        let height = textH + 84
        let panel = BubblePanel(contentRect: NSRect(x: 0, y: 0, width: width, height: height),
                                styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.level = .statusBar
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        let bg = NSVisualEffectView(frame: NSRect(x: 0, y: 0, width: width, height: height))
        bg.material = .popover
        bg.blendingMode = .behindWindow
        bg.state = .active
        bg.wantsLayer = true
        bg.layer?.cornerRadius = 14
        bg.layer?.masksToBounds = true
        label.frame = NSRect(x: 16, y: height - 14 - textH, width: width - 32, height: textH)
        bg.addSubview(label)
        let who = ActionButton(title: L("¿Quién era Copito de Nieve?", "Who was Snowflake the gorilla?")) {
            let url = L("https://es.wikipedia.org/wiki/Copito_de_Nieve", "https://en.wikipedia.org/wiki/Snowflake_(gorilla)")
            if let u = URL(string: url) { NSWorkspace.shared.open(u) }
        }
        who.bezelStyle = .inline
        who.sizeToFit()
        who.frame.origin = CGPoint(x: 14, y: 46)
        bg.addSubview(who)
        let close = ActionButton(title: L("Cerrar", "Close")) { [weak self] in self?.closeCard() }
        close.bezelStyle = .rounded
        close.keyEquivalent = "\r"
        close.sizeToFit()
        close.frame.origin = CGPoint(x: width - 14 - close.frame.width, y: 10)
        bg.addSubview(close)
        if canUndo {
            let u = ActionButton(title: L("Deshacer la trastada", "Undo the mischief")) { [weak self] in
                self?.closeCard(); undo()
            }
            u.bezelStyle = .rounded
            u.sizeToFit()
            u.frame.origin = CGPoint(x: close.frame.minX - 6 - u.frame.width, y: 10)
            bg.addSubview(u)
        }
        panel.contentView = bg
        let vis = w.screen?.visibleFrame ?? w.frame
        let origin = CGPoint(x: min(max(vis.minX + 10, w.frame.midX - width / 2), vis.maxX - width - 10),
                             y: min(w.frame.maxY + 8, vis.maxY - height - 10))
        panel.setFrameOrigin(origin)
        panel.orderFrontRegardless()
        card = panel
    }
}

/// Botón que ejecuta un bloque.
final class ActionButton: NSButton {
    private var block: (() -> Void)?
    convenience init(title: String, _ block: @escaping () -> Void) {
        self.init(frame: .zero)
        self.title = title
        self.block = block
        target = self
        action = #selector(run)
    }
    @objc private func run() { block?() }
}

// MARK: - Regalos de Adviento

/// Montón de regalos en la esquina de abajo a la derecha: uno por cada día de Adviento
/// que ya ha llegado y no se ha abierto. Al hacer clic se abre con su sorpresa.
final class AdventPresents {
    private static let box: CGFloat = 28
    private static let gap: CGFloat = 4
    private static let headroom: CGFloat = 46
    private let palette: [(CGColor, CGColor)] = [
        (CGColor(red: 0.80, green: 0.16, blue: 0.18, alpha: 1), CGColor(red: 1.0, green: 0.84, blue: 0.36, alpha: 1)),
        (CGColor(red: 0.13, green: 0.52, blue: 0.30, alpha: 1), CGColor(red: 0.98, green: 0.96, blue: 0.92, alpha: 1)),
        (CGColor(red: 0.95, green: 0.78, blue: 0.30, alpha: 1), CGColor(red: 0.78, green: 0.14, blue: 0.16, alpha: 1)),
        (CGColor(red: 0.20, green: 0.42, blue: 0.80, alpha: 1), CGColor(red: 0.98, green: 0.96, blue: 0.92, alpha: 1)),
        (CGColor(red: 0.96, green: 0.95, blue: 0.92, alpha: 1), CGColor(red: 0.80, green: 0.16, blue: 0.18, alpha: 1)),
        (CGColor(red: 0.55, green: 0.20, blue: 0.55, alpha: 1), CGColor(red: 1.0, green: 0.84, blue: 0.36, alpha: 1)),
    ]
    private var window: OverlayWindow?
    private var view: DragClickView?
    private var boxes: [(day: Int, layer: CALayer, lid: CALayer)] = []
    private var shownDays: [Int] = []
    private var shownOpened: Set<Int> = []
    /// Volver a leer un regalo ya abierto.
    var onReopen: ((Int) -> Void)?
    private var wiggle: Timer?
    var onOpen: ((Int) -> Void)?

    static var opened: Set<Int> {
        get {
            let year = Calendar.current.component(.year, from: copitoToday())
            guard Prefs.d.integer(forKey: "adventYear") == year else { return [] }
            return Set(Prefs.d.array(forKey: "adventOpenedDays") as? [Int] ?? [])
        }
        set {
            Prefs.d.set(Calendar.current.component(.year, from: copitoToday()), forKey: "adventYear")
            Prefs.d.set(Array(newValue).sorted(), forKey: "adventOpenedDays")
        }
    }

    /// Días que tocan: del 1 a hoy (como mucho el 24), en diciembre, sin abrir.
    static func pendingDays(_ date: Date = copitoToday()) -> [Int] {
        let c = Calendar.current.dateComponents([.month, .day], from: date)
        guard c.month == 12, let d = c.day else { return [] }
        let open = opened
        return (1...min(24, d)).filter { !open.contains($0) }
    }

    func hide() { window?.orderOut(nil); wiggle?.invalidate(); wiggle = nil }
    /// Fuerza a rehacer el montón (por ejemplo, para devolverlo a su sitio).
    func reset() { hide(); window = nil; view = nil; shownDays = [] }

    /// Todos los días de Adviento que ya han llegado, abiertos o no. Se quedan a la vista
    /// hasta Reyes: los abiertos, destapados, para volver a leerlos.
    static func allDays(_ date: Date = copitoToday()) -> [Int] {
        let c = Calendar.current.dateComponents([.month, .day], from: date)
        if c.month == 12, let d = c.day { return Array(1...min(24, d)) }
        if c.month == 1, (c.day ?? 99) <= 6 { return Array(1...24) }
        return []
    }

    /// Pone el montón al día (llamar al arrancar, al cambiar de día y al volver de una pausa).
    private weak var rigForRebuild: ScreenRig?

    func update(on rig: ScreenRig) {
        rigForRebuild = rig
        let days = AdventPresents.allDays()
        let open = AdventPresents.opened
        guard !days.isEmpty else { hide(); window = nil; view = nil; shownDays = []; return }
        if days == shownDays, open == shownOpened, let w = window { w.orderFrontRegardless(); startWiggle(); return }
        build(days, on: rig)
    }

    /// Pirámide de abajo arriba: la base según cuántos haya y cada fila con uno menos.
    private func rows(for n: Int) -> [Int] {
        var cap = max(1, Int(ceil(sqrt(2 * Double(n)))))
        var left = n, out: [Int] = []
        while left > 0 { let k = min(cap, left); out.append(k); left -= k; cap = max(2, cap - 1) }
        return out
    }

    private func build(_ days: [Int], on rig: ScreenRig) {
        hide()
        boxes = []
        shownDays = days
        let open = AdventPresents.opened
        shownOpened = open
        let todayDay = AdventPresents.pendingDays().last
        let B = AdventPresents.box, G = AdventPresents.gap
        let r = rows(for: days.count)
        let width = CGFloat(r.first ?? 1) * (B + G) + 10
        let height = CGFloat(r.count) * (B * 0.92) + AdventPresents.headroom + 12
        let vis = rig.screen.visibleFrame      // por encima del Dock si está siempre visible
        // Abajo a la izquierda, junto al montón de bolas: a la derecha suelen estar las carpetas.
        var frame = CGRect(x: vis.minX + SnowballPile.size.width + 24, y: vis.minY + 4, width: width, height: height)
        // Donde lo dejaste la última vez (se arrastra para moverlo).
        if let o = Prefs.d.array(forKey: "presentsOrigin") as? [Double], o.count == 2 {
            let sf = rig.screen.frame
            frame.origin = CGPoint(x: min(max(sf.minX, CGFloat(o[0])), sf.maxX - width),
                                   y: min(max(sf.minY, CGFloat(o[1])), sf.maxY - height))
        }
        let v = DragClickView(frame: NSRect(origin: .zero, size: frame.size))
        // Por encima de los iconos del escritorio y por debajo de las ventanas.
        let w = OverlayWindow(frame: frame, level: NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1), host: v)
        w.ignoresMouseEvents = false
        v.onClick = { [weak self] p in self?.click(at: p) }
        v.onMoved = { o in Prefs.d.set([Double(o.x), Double(o.y)], forKey: "presentsOrigin") }
        var i = 0
        for (row, count) in r.enumerated() {
            let rowW = CGFloat(count) * (B + G) - G
            let x0 = (width - rowW) / 2
            for k in 0..<count where i < days.count {
                let day = days[i]; i += 1
                let center = CGPoint(x: x0 + CGFloat(k) * (B + G) + B / 2, y: 6 + CGFloat(row) * B * 0.92 + B / 2)
                let (body, lid) = makeBox(day: day, isToday: day == todayDay, opened: open.contains(day))
                body.position = center
                v.root.addSublayer(body)
                boxes.append((day, body, lid))
            }
        }
        window = w
        view = v
        w.orderFrontRegardless()
        startWiggle()
    }

    private func makeBox(day: Int, isToday: Bool, opened: Bool = false) -> (CALayer, CALayer) {
        let B = AdventPresents.box
        let (color, ribbon) = palette[(day * 5) % palette.count]
        let body = CALayer()
        body.bounds = CGRect(x: 0, y: 0, width: B, height: B * 0.82)
        body.backgroundColor = color
        body.cornerRadius = 2.5
        body.shadowColor = CGColor(gray: 0, alpha: 1)
        body.shadowOpacity = 0.35
        body.shadowRadius = 2
        body.shadowOffset = CGSize(width: 0, height: -1.5)
        let v = CALayer()
        v.frame = CGRect(x: B / 2 - 2.5, y: 0, width: 5, height: B * 0.82)
        v.backgroundColor = ribbon
        body.addSublayer(v)
        let shade = CALayer()
        shade.frame = CGRect(x: 0, y: 0, width: B, height: B * 0.82)
        shade.backgroundColor = CGColor(gray: 0, alpha: 0.10)
        shade.cornerRadius = 2.5
        shade.mask = {
            let m = CALayer(); m.frame = CGRect(x: B * 0.55, y: 0, width: B * 0.45, height: B * 0.82)
            m.backgroundColor = CGColor(gray: 0, alpha: 1); return m
        }()
        body.addSublayer(shade)
        // Número del día, en una etiqueta.
        let tag = CATextLayer()
        tag.string = "\(day)"
        tag.fontSize = 10
        tag.font = NSFont.systemFont(ofSize: 10, weight: .heavy)
        tag.alignmentMode = .center
        tag.foregroundColor = CGColor(red: 0.25, green: 0.18, blue: 0.12, alpha: 1)
        tag.backgroundColor = CGColor(red: 1, green: 0.98, blue: 0.93, alpha: 1)
        tag.cornerRadius = 3
        tag.contentsScale = 2
        tag.frame = CGRect(x: B * 0.08, y: B * 0.12, width: 15, height: 12)
        body.addSublayer(tag)
        // Tapa con lazo.
        let lid = CALayer()
        lid.bounds = CGRect(x: 0, y: 0, width: B + 4, height: B * 0.24)
        lid.position = CGPoint(x: B / 2, y: B * 0.82 + B * 0.10)
        lid.backgroundColor = color
        lid.cornerRadius = 2
        lid.shadowColor = CGColor(gray: 0, alpha: 1)
        lid.shadowOpacity = 0.25
        lid.shadowRadius = 1
        lid.shadowOffset = CGSize(width: 0, height: -1)
        let lv = CALayer()
        lv.frame = CGRect(x: (B + 4) / 2 - 2.5, y: 0, width: 5, height: B * 0.24)
        lv.backgroundColor = ribbon
        lid.addSublayer(lv)
        for side in [-1.0, 1.0] as [CGFloat] {
            let loop = CAShapeLayer()
            loop.path = CGPath(ellipseIn: CGRect(x: -5, y: -3, width: 10, height: 6), transform: nil)
            loop.fillColor = ribbon
            loop.strokeColor = CGColor(gray: 0, alpha: 0.15)
            loop.lineWidth = 0.6
            loop.position = CGPoint(x: (B + 4) / 2 + side * 5, y: B * 0.24 + 2.5)
            loop.transform = CATransform3DMakeRotation(side * 0.45, 0, 0, 1)
            lid.addSublayer(loop)
        }
        let knot = CALayer()
        knot.bounds = CGRect(x: 0, y: 0, width: 5, height: 5)
        knot.cornerRadius = 2.5
        knot.backgroundColor = ribbon
        knot.position = CGPoint(x: (B + 4) / 2, y: B * 0.24 + 1.5)
        lid.addSublayer(knot)
        body.addSublayer(lid)
        if opened {
            // Abierto: la tapa apoyada de lado, el hueco oscuro arriba y una estrellita dentro.
            lid.position = CGPoint(x: B + 1, y: B * 0.5)
            lid.transform = CATransform3DMakeRotation(-1.35, 0, 0, 1)
            lid.zPosition = -1
            let hole = CALayer()
            hole.frame = CGRect(x: 1.5, y: B * 0.82 - 4, width: B - 3, height: 3.5)
            hole.backgroundColor = CGColor(gray: 0, alpha: 0.35)
            hole.cornerRadius = 1
            body.addSublayer(hole)
            let star = CATextLayer()
            star.string = "✦"
            star.fontSize = 12
            star.alignmentMode = .center
            star.foregroundColor = CGColor(red: 1, green: 0.86, blue: 0.4, alpha: 1)
            star.shadowColor = star.foregroundColor
            star.shadowOpacity = 0.9
            star.shadowRadius = 3
            star.shadowOffset = .zero
            star.contentsScale = 2
            star.frame = CGRect(x: B / 2 - 7, y: B * 0.82 - 6, width: 14, height: 14)
            body.addSublayer(star)
            body.opacity = 0.92
        }
        if isToday {
            // El de hoy brilla un poco.
            body.shadowColor = CGColor(red: 1, green: 0.85, blue: 0.4, alpha: 1)
            body.shadowOpacity = 0.9
            body.shadowRadius = 6
            body.shadowOffset = .zero
        }
        return (body, lid)
    }

    /// Cada pocos segundos el regalo de hoy da un saltito para llamar la atención.
    private func startWiggle() {
        wiggle?.invalidate()
        let t = Timer(timeInterval: 7, repeats: true) { [weak self] _ in
            guard let self, let last = self.boxes.last, !AdventPresents.opened.contains(last.day) else { return }
            let b = last.layer
            let hop = CAKeyframeAnimation(keyPath: "transform")
            hop.values = [CATransform3DIdentity,
                          CATransform3DConcat(CATransform3DMakeRotation(0.12, 0, 0, 1), CATransform3DMakeTranslation(0, 5, 0)),
                          CATransform3DConcat(CATransform3DMakeRotation(-0.1, 0, 0, 1), CATransform3DMakeTranslation(0, 3, 0)),
                          CATransform3DIdentity].map { NSValue(caTransform3D: $0) }
            hop.duration = 0.6
            b.add(hop, forKey: "hop")
        }
        t.tolerance = 2
        RunLoop.main.add(t, forMode: .common)
        wiggle = t
    }

    private func click(at p: CGPoint) {
        // El de encima primero (los últimos de la lista están más arriba).
        guard let i = boxes.lastIndex(where: { $0.layer.frame.insetBy(dx: -2, dy: -8).contains(p) }) else { return }
        let (day, body, lid) = boxes[i]
        if AdventPresents.opened.contains(day) {
            // Ya abierto: un saltito y su sorpresa otra vez.
            let hop = CAKeyframeAnimation(keyPath: "transform.translation.y")
            hop.values = [0, 5, 0]
            hop.duration = 0.3
            body.add(hop, forKey: "hop")
            Sounds.shared.play("tink", volume: 0.3)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in self?.onReopen?(day) }
            return
        }
        AdventPresents.opened.insert(day)
        Sounds.shared.play("pop", volume: 0.5)
        Sounds.shared.play("chime", volume: 0.45, delay: 0.15)
        CATransaction.begin()
        CATransaction.setCompletionBlock { [weak self] in
            // Se rehace el montón con este regalo ya destapado.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                guard let self, self.window != nil, let rig = self.rigForRebuild else { return }
                self.build(self.shownDays, on: rig)
            }
        }
        // La tapa salta girando.
        let up = CAKeyframeAnimation(keyPath: "position")
        let l0 = lid.position
        up.values = [l0, CGPoint(x: l0.x + 8, y: l0.y + 30), CGPoint(x: l0.x + 16, y: l0.y + 22)].map { NSValue(point: $0) }
        let spin = CABasicAnimation(keyPath: "transform.rotation.z")
        spin.toValue = -1.4
        let g = CAAnimationGroup()
        g.animations = [up, spin]
        g.duration = 0.5
        g.fillMode = .forwards
        g.isRemovedOnCompletion = false
        lid.add(g, forKey: "open")
        // Destello de estrellitas desde dentro.
        let root = body.superlayer
        for k in 0..<14 {
            let d = CALayer()
            let sz = CGFloat.random(in: 2.5...5)
            d.bounds = CGRect(x: 0, y: 0, width: sz, height: sz)
            d.cornerRadius = sz / 2
            d.backgroundColor = k % 2 == 0 ? CGColor(red: 1, green: 0.86, blue: 0.4, alpha: 1) : snowWhite
            d.position = CGPoint(x: body.position.x, y: body.frame.maxY - 2)
            root?.addSublayer(d)
            let a = CGFloat.random(in: 0.3...(.pi - 0.3))
            let end = CGPoint(x: d.position.x + cos(a) * CGFloat.random(in: 14...34), y: d.position.y + sin(a) * CGFloat.random(in: 14...34))
            let mv = CABasicAnimation(keyPath: "position")
            mv.fromValue = NSValue(point: d.position)
            mv.toValue = NSValue(point: end)
            mv.timingFunction = CAMediaTimingFunction(name: .easeOut)
            let fd = CABasicAnimation(keyPath: "opacity")
            fd.fromValue = 1
            fd.toValue = 0
            let dg = CAAnimationGroup()
            dg.animations = [mv, fd]
            dg.duration = 0.8
            d.position = end
            d.opacity = 0
            d.add(dg, forKey: "spark")
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { d.removeFromSuperlayer() }
        }
        CATransaction.commit()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.55) { [weak self] in self?.onOpen?(day) }
    }
}

// MARK: - Fondos de pantalla

/// Fondos: los que vienen con la app (Resources/Fondos) y los que dejes en
/// Imágenes/Copito Fondos.
enum Wallpapers {
    static let extensions: Set<String> = ["jpg", "jpeg", "png", "heic", "tif", "tiff"]

    static var userFolder: URL {
        FileManager.default.urls(for: .picturesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent(L("Copito Fondos", "Copito Wallpapers"), isDirectory: true)
    }

    static func all() -> [URL] {
        var urls: [URL] = []
        let fm = FileManager.default
        for folder in [Bundle.main.resourceURL?.appendingPathComponent("Wallpapers"), userFolder].compactMap({ $0 }) {
            let items = (try? fm.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
            urls += items.filter { extensions.contains($0.pathExtension.lowercased()) }
        }
        return urls.sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
    }

    static func title(_ url: URL) -> String {
        if url.deletingPathExtension().lastPathComponent == "Midnight Blue" { return L("Azul noche", "Midnight Blue") }
        return url.deletingPathExtension().lastPathComponent
            .replacingOccurrences(of: "_", with: " ")
            .replacingOccurrences(of: "-", with: " ")
    }

    /// Copia fuera de la app de los fondos que trae Copito: si alguien borra o reinstala
    /// la app, el escritorio no se queda en gris apuntando a un archivo que ya no existe.
    static var supportFolder: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Copito/Wallpapers", isDirectory: true)
    }

    private static func isInsideApp(_ url: URL) -> Bool {
        url.standardizedFileURL.path.hasPrefix(Bundle.main.bundleURL.standardizedFileURL.path + "/")
    }

    /// Los fondos de dentro de la app se usan desde su copia en Application Support.
    private static func stableCopy(of url: URL) -> URL {
        guard isInsideApp(url) else { return url }
        let fm = FileManager.default
        let dest = supportFolder.appendingPathComponent(url.lastPathComponent)
        do {
            try fm.createDirectory(at: supportFolder, withIntermediateDirectories: true)
            if fm.fileExists(atPath: dest.path) { try fm.removeItem(at: dest) }
            try fm.copyItem(at: url, to: dest)
            return dest
        } catch {
            dlog("wallpaper copy failed: \(error)")
            return url
        }
    }

    /// true si el fondo puesto ahora es uno de Copito.
    static var copitoWallpaperActive: Bool { !Prefs.wallpaper.isEmpty }

    /// Pone el fondo en todas las pantallas. La primera vez guarda el que había.
    /// Solo se llama cuando el usuario elige un fondo: Copito nunca lo cambia por su cuenta.
    static func apply(_ url: URL) {
        if Prefs.originalWallpaper.isEmpty, let screen = NSScreen.main,
           let current = NSWorkspace.shared.desktopImageURL(for: screen) {
            Prefs.originalWallpaper = current.path
        }
        let target = stableCopy(of: url)
        for screen in NSScreen.screens {
            try? NSWorkspace.shared.setDesktopImageURL(target, for: screen, options: [:])
        }
        Prefs.wallpaper = target.path
    }

    static func restoreOriginal() {
        guard !Prefs.originalWallpaper.isEmpty else { return }
        let url = URL(fileURLWithPath: Prefs.originalWallpaper)
        if FileManager.default.fileExists(atPath: url.path) {
            for screen in NSScreen.screens {
                try? NSWorkspace.shared.setDesktopImageURL(url, for: screen, options: [:])
            }
        }
        Prefs.wallpaper = ""
    }

    /// Versiones anteriores ponían el fondo directamente desde dentro de la app
    /// (y la primera, desde la carpeta Fondos). Se pasa a la copia estable.
    static func migrate() {
        let path = Prefs.wallpaper
        guard !path.isEmpty else { return }
        let url = URL(fileURLWithPath: path)
        // Si el usuario ya ha puesto otro fondo por su cuenta, no tocar nada.
        if let screen = NSScreen.main, let current = NSWorkspace.shared.desktopImageURL(for: screen),
           current.standardizedFileURL.path != url.standardizedFileURL.path {
            Prefs.wallpaper = ""
            return
        }
        let oldBundled = path.hasSuffix("Azul noche.png") || path.hasSuffix("Midnight Blue.png")
        guard isInsideApp(url) || (oldBundled && !path.hasPrefix(supportFolder.path)) else { return }
        guard let bundled = Bundle.main.url(forResource: "Midnight Blue", withExtension: "png", subdirectory: "Wallpapers") else { return }
        let source = isInsideApp(url) && FileManager.default.fileExists(atPath: path) ? url : bundled
        apply(source)
    }

    static func openFolder() {
        try? FileManager.default.createDirectory(at: userFolder, withIntermediateDirectories: true)
        NSWorkspace.shared.open(userFolder)
    }
}

// MARK: - Jardín: muñecos de nieve y árboles

/// Vista arrastrable: un clic corto hace su acción y arrastrar la mueve.
final class DragView: HostView {
    var onClick: (() -> Void)?
    var onDragStart: (() -> Void)?
    var onDrop: (() -> Void)?
    var onRightClick: ((NSEvent) -> Void)?
    private var start: CGPoint = .zero
    private var ignoreUp = false
    private var origin: CGPoint = .zero
    private var moved = false

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseDown(with event: NSEvent) {
        if event.modifierFlags.contains(.control) { ignoreUp = true; onRightClick?(event); return }
        ignoreUp = false
        start = NSEvent.mouseLocation
        origin = window?.frame.origin ?? .zero
        moved = false
    }
    override func rightMouseDown(with event: NSEvent) { onRightClick?(event) }
    override func mouseDragged(with event: NSEvent) {
        if ignoreUp { return }
        let p = NSEvent.mouseLocation
        if !moved && hypot(p.x - start.x, p.y - start.y) < 4 { return }
        if !moved { moved = true; onDragStart?(); NSCursor.closedHand.set() }
        window?.setFrameOrigin(CGPoint(x: origin.x + p.x - start.x, y: origin.y + p.y - start.y))
    }
    override func mouseUp(with event: NSEvent) {
        if ignoreUp { ignoreUp = false; return }
        if moved { onDrop?(); NSCursor.openHand.set() } else { onClick?() }
    }
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach { removeTrackingArea($0) }
        addTrackingArea(NSTrackingArea(rect: bounds, options: [.cursorUpdate, .activeAlways, .inVisibleRect],
                                       owner: self, userInfo: nil))
    }
    override func cursorUpdate(with event: NSEvent) { NSCursor.openHand.set() }
}

enum YardKind: String { case snowman, tree }

/// Opción de menú que ejecuta un bloque (para los menús de clic derecho).
final class BlockMenuItem: NSMenuItem {
    private let block: () -> Void
    init(_ title: String, _ block: @escaping () -> Void) {
        self.block = block
        super.init(title: title, action: #selector(run), keyEquivalent: "")
        target = self
    }
    required init(coder: NSCoder) { fatalError() }
    @objc private func run() { block() }
}

/// Puntos de los adornos del árbol (Resources/yard.py), en puntos con la y hacia arriba.
enum TreeAnchors {
    static let lights: [CGPoint] = [CGPoint(x: 36.8, y: 87.4), CGPoint(x: 38.9, y: 84.6), CGPoint(x: 42.5, y: 81.1), CGPoint(x: 47.7, y: 76.9), CGPoint(x: 54.4, y: 72.0), CGPoint(x: 34.2, y: 67.5), CGPoint(x: 35.9, y: 65.1), CGPoint(x: 38.6, y: 62.4), CGPoint(x: 42.5, y: 59.4), CGPoint(x: 47.5, y: 56.0), CGPoint(x: 53.6, y: 52.2), CGPoint(x: 60.8, y: 48.2), CGPoint(x: 31.7, y: 44.7), CGPoint(x: 33.4, y: 42.3), CGPoint(x: 36.2, y: 39.7), CGPoint(x: 40.1, y: 36.8), CGPoint(x: 45.1, y: 33.6), CGPoint(x: 51.2, y: 30.2), CGPoint(x: 58.4, y: 26.5), CGPoint(x: 66.7, y: 22.6)]
    static let baubles: [CGPoint] = [CGPoint(x: 34.8, y: 74.8), CGPoint(x: 42.5, y: 71.2), CGPoint(x: 50.2, y: 74.8), CGPoint(x: 30.2, y: 48.2), CGPoint(x: 42.5, y: 52.2), CGPoint(x: 54.8, y: 48.2), CGPoint(x: 28.5, y: 27.5), CGPoint(x: 42.5, y: 22.9), CGPoint(x: 56.5, y: 27.5)]
    static let canes: [CGPoint] = [CGPoint(x: 22.5, y: 33.0), CGPoint(x: 58.5, y: 38.0), CGPoint(x: 31.5, y: 57.0), CGPoint(x: 52.5, y: 75.0)]
    static let star = CGPoint(x: 42.5, y: 103.0)
}

/// Un muñeco o un árbol: una ventanita propia que se puede arrastrar y que se apoya
/// encima de otra ventana o en el suelo.
final class YardItem {
    let kind: YardKind
    let baseSize: CGSize
    private(set) var size: CGSize
    /// Todo el dibujo va aquí dentro, a tamaño base; el tamaño final es una escala.
    let stage = CALayer()
    let view: DragView
    let window: OverlayWindow
    var attachedTo: CGWindowID?
    var offsetX: CGFloat = 0
    var level = 0
    var dragging = false
    var hidden = false
    /// Bolas puestas en un muñeco que montas a mano: 1 base, 2 cuerpo, 3 terminado.
    private(set) var built = 3
    var isPartial: Bool { kind == .snowman && built < 3 }
    var parts: [String: CALayer] = [:]
    private var decorations: [CALayer] = []

    init(kind: YardKind) {
        self.kind = kind
        baseSize = kind == .snowman ? CGSize(width: 60, height: 98) : CGSize(width: 85, height: 118)
        size = CGSize(width: baseSize.width * Prefs.artScale, height: baseSize.height * Prefs.artScale)
        view = DragView(frame: NSRect(origin: .zero, size: size))
        window = OverlayWindow(frame: CGRect(origin: .zero, size: size),
                               level: NSWindow.Level(rawValue: NSWindow.Level.normal.rawValue + 1), host: view)
        window.ignoresMouseEvents = false
        stage.anchorPoint = .zero
        stage.bounds = CGRect(origin: .zero, size: baseSize)
        stage.position = .zero
        stage.setAffineTransform(CGAffineTransform(scaleX: Prefs.artScale, y: Prefs.artScale))
        view.root.addSublayer(stage)
        if kind == .snowman {
            for name in ["arms", "base", "mid", "head", "face"] { parts[name] = layer("snowman_" + name) }
        } else {
            parts["body"] = layer("tree")
        }
    }

    private func layer(_ image: String) -> CALayer {
        let l = CALayer()
        l.contents = loadSprite(image)
        l.contentsScale = 2
        l.frame = stage.bounds
        stage.addSublayer(l)
        return l
    }

    /// Aplica el tamaño elegido en el menú sin mover el punto de apoyo.
    func applyScale() {
        let k = Prefs.artScale
        let foot = bottomCenter
        size = CGSize(width: baseSize.width * k, height: baseSize.height * k)
        CATransaction.begin()
        CATransaction.setAnimationDuration(0.25)
        stage.setAffineTransform(CGAffineTransform(scaleX: k, y: k))
        CATransaction.commit()
        setBottomCenter(foot)
    }

    /// Mueve el punto de apoyo con su ancla (centro, el borde inferior).
    var bottomCenter: CGPoint { CGPoint(x: window.frame.midX, y: window.frame.minY) }
    func setBottomCenter(_ p: CGPoint, animate: Bool = false) {
        window.setFrame(CGRect(x: p.x - size.width / 2, y: p.y, width: size.width, height: size.height),
                        display: false, animate: animate)
    }

    /// El dibujo tal como está (con adornos), para llevárselo como una capa suelta.
    func snapshot() -> CGImage? {
        let px = 2
        guard let ctx = CGContext(data: nil, width: Int(baseSize.width) * px, height: Int(baseSize.height) * px,
                                  bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        ctx.scaleBy(x: CGFloat(px), y: CGFloat(px))
        stage.render(in: ctx)
        return ctx.makeImage()
    }
    var leaving = false
    /// Lo puso Copito esta noche: "Deshacer la trastada" lo quita.
    var mischief = false

    func show() { if hidden { hidden = false; window.orderFrontRegardless() } }
    func hide() { if !hidden { hidden = true; window.orderOut(nil) } }

    // MARK: Animaciones del muñeco

    /// Altura (en puntos, desde los pies) del centro de la bola que toca poner encima.
    var nextBallHeight: CGFloat {
        let k = Prefs.artScale
        return (built <= 1 ? 196 - 100.0 : 196 - 60.0) / 2 * k
    }

    /// Enseña solo las bolas puestas. Con `animated`, la nueva cae con un "plof".
    func setBuilt(_ n: Int, animated: Bool) {
        let before = built
        built = max(1, min(3, n))
        let visible: [String: Bool] = ["base": true, "mid": built >= 2, "head": built >= 3,
                                       "arms": built >= 3, "face": built >= 3]
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for (name, on) in visible { parts[name]?.isHidden = !on }
        CATransaction.commit()
        guard animated, built > before else { return }
        let canvas = CGSize(width: 120, height: 196)
        let centers: [String: CGPoint] = ["base": CGPoint(x: 60, y: 152), "mid": CGPoint(x: 60, y: 100),
                                          "head": CGPoint(x: 60, y: 60), "arms": CGPoint(x: 60, y: 96),
                                          "face": CGPoint(x: 60, y: 60)]
        let names: [String] = built == 1 ? ["base"] : built == 2 ? ["mid"] : ["head", "arms", "face"]
        for (i, name) in names.enumerated() {
            guard let l = parts[name], let c = centers[name] else { continue }
            setAnchor(l, unit: CGPoint(x: c.x / canvas.width, y: 1 - c.y / canvas.height))
            let squash = CAKeyframeAnimation(keyPath: "transform")
            let t = { (x: CGFloat, y: CGFloat) in NSValue(caTransform3D: CATransform3DMakeScale(x, y, 1)) }
            squash.values = i == 0 ? [t(1.25, 0.7), t(0.92, 1.1), t(1.04, 0.97), t(1, 1)]
                                   : [t(0.01, 0.01), t(1.2, 1.2), t(0.95, 0.95), t(1, 1)]
            squash.keyTimes = [0, 0.35, 0.7, 1]
            squash.duration = 0.4
            squash.beginTime = CACurrentMediaTime() + Double(i) * 0.25
            squash.fillMode = .backwards
            l.add(squash, forKey: "plof")
        }
        // La base también se aplasta un poco al recibir peso.
        if built >= 2, let base = parts["base"] {
            setAnchor(base, unit: CGPoint(x: 0.5, y: 0))
            let s = CAKeyframeAnimation(keyPath: "transform.scale.y")
            s.values = [1, 0.9, 1.03, 1]
            s.duration = 0.35
            base.add(s, forKey: "weight")
        }
    }

    /// Las tres bolas aparecen una a una y luego la cara, el sombrero y los brazos.
    func assemble() {
        let canvas = CGSize(width: 120, height: 196)        // lienzo del dibujo, en píxeles
        let centers: [String: CGPoint] = ["base": CGPoint(x: 60, y: 152), "mid": CGPoint(x: 60, y: 100),
                                          "head": CGPoint(x: 60, y: 60), "arms": CGPoint(x: 60, y: 96),
                                          "face": CGPoint(x: 60, y: 60)]
        let order = ["base", "mid", "head", "arms", "face"]
        for (i, name) in order.enumerated() {
            guard let l = parts[name], let c = centers[name] else { continue }
            setAnchor(l, unit: CGPoint(x: c.x / canvas.width, y: 1 - c.y / canvas.height))
            let pop = CAKeyframeAnimation(keyPath: "transform.scale")
            pop.values = [0.01, 1.18, 0.94, 1]
            pop.keyTimes = [0, 0.55, 0.8, 1]
            pop.duration = 0.42
            pop.beginTime = CACurrentMediaTime() + Double(i) * 0.28
            pop.fillMode = .backwards
            l.add(pop, forKey: "pop")
            Sounds.shared.play("pop", volume: 0.35, delay: Double(i) * 0.28)
        }
    }

    /// Saluda: mueve los brazos y da un saltito con el sombrero.
    func wave() {
        if let arms = parts["arms"] {
            setAnchor(arms, unit: CGPoint(x: 0.5, y: 1 - 96.0 / 196))
            let a = CAKeyframeAnimation(keyPath: "transform.rotation.z")
            a.values = [0, 0.18, -0.14, 0.12, -0.06, 0]
            a.duration = 0.9
            arms.add(a, forKey: "wave")
        }
        for name in ["head", "face"] {
            let hop = CAKeyframeAnimation(keyPath: "transform.translation.y")
            hop.values = [0, 5, 0, 2, 0]
            hop.duration = 0.5
            parts[name]?.add(hop, forKey: "hop")
        }
        Sounds.shared.play("tink", volume: 0.3)
        Sounds.shared.play("tink", volume: 0.25, delay: 0.18)
    }

    private func setAnchor(_ l: CALayer, unit: CGPoint) {
        let b = l.bounds
        l.anchorPoint = unit
        l.position = CGPoint(x: b.width * unit.x, y: b.height * unit.y)
    }

    // MARK: Árbol

    /// El árbol brota desde el tronco.
    func grow() {
        guard let body = parts["body"] else { return }
        setAnchor(body, unit: CGPoint(x: 0.5, y: 0.06))
        let g = CAKeyframeAnimation(keyPath: "transform.scale")
        g.values = [0.05, 1.08, 0.97, 1]
        g.keyTimes = [0, 0.6, 0.85, 1]
        g.duration = 1.1
        body.add(g, forKey: "grow")
        Sounds.shared.play("fluff", volume: 0.3)
    }

    /// Plantar: se cava un hoyo (salta la nieve), asoma un brote que se mece, el árbol
    /// crece a estirones, se sacude la nieve de las ramas y brilla un destello arriba.
    func plant() {
        guard let body = parts["body"] else { return }
        let now = CACurrentMediaTime()
        let foot = CGPoint(x: baseSize.width / 2, y: 6)

        // 1. El hoyo: puñados de nieve que saltan a los lados (0 a 0.7 s).
        for i in 0..<14 {
            let d = CALayer()
            let r = CGFloat.random(in: 1.6...3.2)
            d.bounds = CGRect(x: 0, y: 0, width: r * 2, height: r * 2)
            d.cornerRadius = r
            d.backgroundColor = snowWhite
            d.position = foot
            d.opacity = 0
            stage.addSublayer(d)
            let side: CGFloat = i % 2 == 0 ? -1 : 1
            let dx = side * CGFloat.random(in: 8...30)
            let up = CGFloat.random(in: 14...34)
            let path = CGMutablePath()
            path.move(to: foot)
            path.addQuadCurve(to: CGPoint(x: foot.x + dx, y: foot.y - 2),
                              control: CGPoint(x: foot.x + dx * 0.5, y: foot.y + up * 2))
            let fly = CAKeyframeAnimation(keyPath: "position")
            fly.path = path
            let fade = CAKeyframeAnimation(keyPath: "opacity")
            fade.values = [1, 1, 0]
            fade.keyTimes = [0, 0.7, 1]
            let g = CAAnimationGroup()
            g.animations = [fly, fade]
            g.duration = 0.55
            g.beginTime = now + Double(i / 2) * 0.09
            g.fillMode = .both
            g.isRemovedOnCompletion = false
            d.add(g, forKey: "dig")
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) { d.removeFromSuperlayer() }
        }
        for k in 0..<4 { Sounds.shared.play("fluff", volume: 0.25, delay: Double(k) * 0.18) }

        // 2. Brote: dos hojitas que asoman y se mecen (0.75 a 1.6 s).
        let sprout = CAShapeLayer()
        let sp = CGMutablePath()
        sp.move(to: CGPoint(x: 0, y: 0)); sp.addLine(to: CGPoint(x: 0, y: 9))
        sp.addEllipse(in: CGRect(x: -7, y: 7, width: 7, height: 4))
        sp.addEllipse(in: CGRect(x: 0, y: 8, width: 7, height: 4))
        sprout.path = sp
        sprout.strokeColor = CGColor(red: 0.3, green: 0.6, blue: 0.3, alpha: 1)
        sprout.fillColor = CGColor(red: 0.42, green: 0.78, blue: 0.4, alpha: 1)
        sprout.lineWidth = 1.4
        sprout.position = CGPoint(x: foot.x, y: foot.y - 2)
        sprout.transform = CATransform3DMakeScale(0.01, 0.01, 1)
        stage.addSublayer(sprout)
        let popS = CAKeyframeAnimation(keyPath: "transform.scale")
        popS.values = [0.01, 1.3, 1]
        popS.duration = 0.3
        popS.beginTime = now + 0.75
        popS.fillMode = .both
        popS.isRemovedOnCompletion = false
        let sway = CAKeyframeAnimation(keyPath: "transform.rotation.z")
        sway.values = [0, 0.25, -0.2, 0.12, 0]
        sway.duration = 0.6
        sway.beginTime = now + 1.0
        sprout.add(popS, forKey: "pop")
        sprout.add(sway, forKey: "sway")
        Sounds.shared.play("pop", volume: 0.35, delay: 0.75)

        // 3. Crece a estirones: tres saltos con rebote (1.6 a 3.4 s).
        setAnchor(body, unit: CGPoint(x: 0.5, y: 0.04))
        let grow = CAKeyframeAnimation(keyPath: "transform")
        let sc = { (x: CGFloat, y: CGFloat) in NSValue(caTransform3D: CATransform3DMakeScale(x, y, 1)) }
        grow.values = [sc(0.01, 0.01), sc(0.01, 0.01),
                       sc(0.32, 0.38), sc(0.3, 0.3),
                       sc(0.62, 0.7), sc(0.6, 0.6),
                       sc(1.04, 1.12), sc(0.97, 0.94), sc(1, 1)]
        grow.keyTimes = [0, 0.02, 0.12, 0.3, 0.42, 0.6, 0.74, 0.88, 1]
        grow.duration = 1.8
        grow.beginTime = now + 1.6
        grow.fillMode = .backwards
        body.add(grow, forKey: "grow")
        for (k, t) in [0.0, 0.55, 1.1].enumerated() {
            Sounds.shared.play(k == 2 ? "fluff" : "pop", volume: 0.3 + Float(k) * 0.1, delay: 1.6 + t)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.65) {
            CATransaction.begin()
            CATransaction.setCompletionBlock { sprout.removeFromSuperlayer() }
            let out = CABasicAnimation(keyPath: "opacity")
            out.toValue = 0
            out.duration = 0.25
            sprout.opacity = 0
            sprout.add(out, forKey: "out")
            CATransaction.commit()
        }

        // 4. Se sacude: meneo y la nieve cae de las ramas (3.5 s).
        let shake = CAKeyframeAnimation(keyPath: "transform.rotation.z")
        shake.values = [0, 0.06, -0.05, 0.035, -0.02, 0]
        shake.duration = 0.6
        shake.beginTime = now + 3.5
        body.add(shake, forKey: "shake")
        for _ in 0..<16 {
            let d = CALayer()
            let r = CGFloat.random(in: 1.2...2.4)
            d.bounds = CGRect(x: 0, y: 0, width: r * 2, height: r * 2)
            d.cornerRadius = r
            d.backgroundColor = snowWhite
            let start = CGPoint(x: foot.x + CGFloat.random(in: -30...30), y: CGFloat.random(in: 30...90))
            d.position = start
            d.opacity = 0
            stage.addSublayer(d)
            let fall = CABasicAnimation(keyPath: "position")
            fall.fromValue = NSValue(point: start)
            fall.toValue = NSValue(point: CGPoint(x: start.x + CGFloat.random(in: -10...10), y: 2))
            fall.timingFunction = CAMediaTimingFunction(name: .easeIn)
            let fade = CAKeyframeAnimation(keyPath: "opacity")
            fade.values = [0, 1, 1, 0]
            fade.keyTimes = [0, 0.1, 0.8, 1]
            let g = CAAnimationGroup()
            g.animations = [fall, fade]
            g.duration = Double.random(in: 0.5...0.9)
            g.beginTime = now + 3.55 + Double.random(in: 0...0.25)
            g.fillMode = .both
            g.isRemovedOnCompletion = false
            d.add(g, forKey: "fall")
            DispatchQueue.main.asyncAfter(deadline: .now() + 5) { d.removeFromSuperlayer() }
        }
        Sounds.shared.play("fluff", volume: 0.4, delay: 3.5)

        // 5. Destello en la punta.
        let flash = CAShapeLayer()
        let fp = CGMutablePath()
        for i in 0..<8 {
            let a = CGFloat(i) * .pi / 4
            let len: CGFloat = i % 2 == 0 ? 9 : 5
            fp.move(to: .zero)
            fp.addLine(to: CGPoint(x: cos(a) * len, y: sin(a) * len))
        }
        flash.path = fp
        flash.strokeColor = CGColor(red: 1, green: 0.92, blue: 0.55, alpha: 1)
        flash.lineWidth = 1.6
        flash.lineCap = .round
        flash.shadowColor = flash.strokeColor
        flash.shadowOpacity = 1
        flash.shadowRadius = 4
        flash.shadowOffset = .zero
        flash.position = TreeAnchors.star
        flash.opacity = 0
        stage.addSublayer(flash)
        let tw = CAKeyframeAnimation(keyPath: "transform")
        tw.values = [CATransform3DMakeScale(0.1, 0.1, 1), CATransform3DMakeRotation(0.6, 0, 0, 1),
                     CATransform3DConcat(CATransform3DMakeScale(0.4, 0.4, 1), CATransform3DMakeRotation(1.2, 0, 0, 1))]
            .map { NSValue(caTransform3D: $0) }
        let op = CAKeyframeAnimation(keyPath: "opacity")
        op.values = [0, 1, 0]
        let fg = CAAnimationGroup()
        fg.animations = [tw, op]
        fg.duration = 0.7
        fg.beginTime = now + 4.2
        fg.fillMode = .both
        fg.isRemovedOnCompletion = false
        flash.add(fg, forKey: "twinkle")
        Sounds.shared.play("chime", volume: 0.45, delay: 4.2)
        DispatchQueue.main.asyncAfter(deadline: .now() + 5.2) { flash.removeFromSuperlayer() }
    }

    /// Cada clic, un paso más de adornos: luces, bolas, bastones y la estrella.
    func decorate(to newLevel: Int, animated: Bool) {
        level = min(4, newLevel)
        decorations.forEach { $0.removeFromSuperlayer() }
        decorations = []
        let colors: [CGColor] = [CGColor(red: 1, green: 0.32, blue: 0.32, alpha: 1), CGColor(red: 1, green: 0.85, blue: 0.3, alpha: 1),
                                 CGColor(red: 0.35, green: 0.68, blue: 1, alpha: 1), CGColor(red: 0.5, green: 1, blue: 0.55, alpha: 1)]
        var fresh: [CALayer] = []
        if level >= 1 {
            for (i, p) in TreeAnchors.lights.enumerated() {
                let l = CALayer()
                let c = colors[i % colors.count]
                l.bounds = CGRect(x: 0, y: 0, width: 4.4, height: 4.4)
                l.cornerRadius = 2.2
                l.backgroundColor = c
                l.shadowColor = c
                l.shadowOpacity = 1
                l.shadowRadius = 3
                l.shadowOffset = .zero
                l.position = p
                let tw = CAKeyframeAnimation(keyPath: "opacity")
                tw.values = [1, 0.35, 1]
                tw.duration = Double.random(in: 1.2...2.4)
                tw.repeatCount = .infinity
                tw.timeOffset = Double.random(in: 0...2)
                l.add(tw, forKey: "twinkle")
                decorations.append(l)
                if level == 1 { fresh.append(l) }
            }
        }
        if level >= 2 {
            let bc: [CGColor] = [CGColor(red: 0.86, green: 0.16, blue: 0.24, alpha: 1), CGColor(red: 0.95, green: 0.75, blue: 0.16, alpha: 1),
                                 CGColor(red: 0.24, green: 0.47, blue: 0.9, alpha: 1)]
            for (i, p) in TreeAnchors.baubles.enumerated() {
                let l = CALayer()
                l.bounds = CGRect(x: 0, y: 0, width: 8, height: 8)
                l.cornerRadius = 4
                l.backgroundColor = bc[i % bc.count]
                l.borderColor = CGColor(gray: 0, alpha: 0.25)
                l.borderWidth = 0.6
                l.position = p
                let shine = CALayer()
                shine.frame = CGRect(x: 4.6, y: 4.6, width: 2, height: 2)
                shine.cornerRadius = 1
                shine.backgroundColor = CGColor(gray: 1, alpha: 0.9)
                l.addSublayer(shine)
                decorations.append(l)
                if level == 2 { fresh.append(l) }
            }
        }
        if level >= 3 {
            let cane = loadSprite("candycane")
            for (i, p) in TreeAnchors.canes.enumerated() {
                let l = CALayer()
                l.contents = cane
                l.contentsScale = 2
                l.bounds = CGRect(x: 0, y: 0, width: 8, height: 14.4)
                l.position = p
                if i % 2 == 1 { l.transform = CATransform3DMakeScale(-1, 1, 1) }
                decorations.append(l)
                if level == 3 { fresh.append(l) }
            }
        }
        if level >= 4 {
            let l = CALayer()
            l.contents = goldStar
            l.bounds = CGRect(x: 0, y: 0, width: 24, height: 24)
            l.position = TreeAnchors.star
            l.shadowColor = CGColor(red: 1, green: 0.85, blue: 0.4, alpha: 1)
            l.shadowOpacity = 1
            l.shadowRadius = 7
            l.shadowOffset = .zero
            let pulse = CABasicAnimation(keyPath: "shadowRadius")
            pulse.fromValue = 4
            pulse.toValue = 10
            pulse.duration = 1.1
            pulse.autoreverses = true
            pulse.repeatCount = .infinity
            l.add(pulse, forKey: "pulse")
            decorations.append(l)
            if level == 4 { fresh.append(l) }
        }
        decorations.forEach { stage.addSublayer($0) }
        guard animated else { return }
        for (i, l) in fresh.enumerated() {
            let pop = CAKeyframeAnimation(keyPath: "transform.scale")
            pop.values = [0.01, 1.4, 1]
            pop.duration = 0.3
            pop.beginTime = CACurrentMediaTime() + Double(i) * 0.035
            pop.fillMode = .backwards
            l.add(pop, forKey: "pop")
        }
        Sounds.shared.play(level == 4 ? "chime" : "tink", volume: level == 4 ? 0.45 : 0.3)
    }

    /// Con todos los adornos puestos, un clic hace que las luces se enciendan en ola.
    func sparkle() {
        for (i, l) in decorations.enumerated() where l.cornerRadius == 2.2 {
            let f = CAKeyframeAnimation(keyPath: "transform.scale")
            f.values = [1, 2, 1]
            f.duration = 0.35
            f.beginTime = CACurrentMediaTime() + Double(i) * 0.04
            l.add(f, forKey: "wave")
        }
        Sounds.shared.play("chime", volume: 0.35)
    }

    /// Se cae al suelo dando una vuelta.
    func tumble(to ground: CGPoint) {
        attachedTo = nil
        setBottomCenter(ground, animate: true)
        let spin = CAKeyframeAnimation(keyPath: "transform.rotation.z")
        spin.values = [0, 0.35, -0.2, 0.08, 0]
        spin.duration = 0.7
        for l in stage.sublayers ?? [] { l.add(spin, forKey: "tumble") }
        Sounds.shared.play("thud", volume: 0.5)
    }
}

/// Los muñecos y árboles: dónde están, a qué ventana van pegados y cómo se guardan.
final class Yard {
    private(set) var items: [YardItem] = []
    func rescale() { items.forEach { $0.applyScale() } }
    static let maxTrees = 12
    weak var piles: PileManager?
    var dock: DockSnow?
    /// Identificador especial: "va encima del Dock".
    static let onDock = CGWindowID(UInt32.max)
    var groundRig: ScreenRig?
    /// Todas las pantallas: un muñeco o árbol llevado a otra pantalla se apoya en el suelo de esa.
    var allRigs: () -> [ScreenRig] = { [] }
    var groundBaseY: () -> CGFloat = { 0 }

    var snowmen: Int { items.filter { $0.kind == .snowman }.count }
    var trees: Int { items.filter { $0.kind == .tree }.count }

    /// Altura del suelo en coordenadas globales.
    private var groundY: CGFloat {
        guard let rig = groundRig else { return 0 }
        return rig.frame.minY + groundBaseY() + 2
    }

    /// Suelo de la pantalla que hay debajo de esa x (con pantallas a distinta altura).
    private func groundY(atX x: CGFloat) -> CGFloat {
        if let r = allRigs().first(where: { x >= $0.frame.minX && x < $0.frame.maxX }) {
            return r.frame.minY + groundBaseY() + 2
        }
        return groundY
    }

    private func wire(_ item: YardItem) {
        item.view.onDragStart = { [weak item] in item?.dragging = true; item?.attachedTo = nil }
        item.view.onDrop = { [weak self, weak item] in
            guard let self, let item else { return }
            item.dragging = false
            self.place(item)
        }
        // Clic derecho (o control-clic): viene un elfo y se lo lleva. Sin menús.
        item.view.onRightClick = { [weak self, weak item] _ in
            guard let self, let item, !item.leaving else { return }
            self.dismiss(item)
        }
        item.view.onClick = { [weak self, weak item] in
            guard let self, let item else { return }
            if item.kind == .snowman { item.wave() }
            else if item.level < 4 {
                item.decorate(to: item.level + 1, animated: true)
                if item.level == 4 { item.sparkle() }
                self.save()
            } else {
                // Con todo puesto, otro clic lo deja sin adornos para empezar de nuevo.
                item.decorate(to: 0, animated: false)
                Sounds.shared.play("fluff", volume: 0.3)
                self.save()
            }
        }
    }

    @discardableResult
    func add(_ kind: YardKind, atX x: CGFloat? = nil, level: Int = 0, animated: Bool) -> YardItem? {
        guard let rig = groundRig else { return nil }
        let item = YardItem(kind: kind)
        let vis = rig.screen.visibleFrame
        let sameKind = items.filter { $0.kind == kind }.count
        let defaultX = kind == .snowman
            ? vis.minX + SnowballPile.size.width + 50 + CGFloat(sameKind) * 70
            : vis.maxX - 90 - CGFloat(sameKind) * 110
        item.setBottomCenter(CGPoint(x: x ?? defaultX, y: groundY(atX: x ?? defaultX)))
        wire(item)
        items.append(item)
        item.window.orderFrontRegardless()
        if kind == .tree { item.decorate(to: level, animated: false) }
        if animated {
            if kind == .snowman { item.assemble() } else { item.plant() }
        }
        save()
        return item
    }

    /// Al soltarlo: encima de la ventana más cercana bajo sus pies, o al suelo.
    private func place(_ item: YardItem) {
        let foot = item.bottomCenter
        if let d = dock, let f = d.frame, let sy = d.surfaceY(atX: foot.x), abs(foot.y - sy) < 50 {
            item.attachedTo = Yard.onDock
            item.offsetX = foot.x - f.minX
            item.setBottomCenter(CGPoint(x: foot.x, y: sy - 2), animate: true)
            Sounds.shared.play("fluff", volume: 0.3)
            save()
            return
        }
        let windows = piles?.lastWindows ?? visibleWindows()
        if let w = windows.first(where: { foot.x > $0.rect.minX + 12 && foot.x < $0.rect.maxX - 12
                                          && abs(foot.y - $0.rect.maxY) < 60 }) {
            item.attachedTo = w.id
            item.offsetX = foot.x - w.rect.minX
            item.setBottomCenter(CGPoint(x: foot.x, y: w.rect.maxY - 3), animate: true)
            Sounds.shared.play("fluff", volume: 0.3)
        } else {
            item.attachedTo = nil
            item.setBottomCenter(CGPoint(x: foot.x, y: groundY(atX: foot.x)), animate: true)
            Sounds.shared.play("thud", volume: 0.35)
        }
        save()
    }

    /// Cada vuelta: seguir a su ventana, caerse si la mueven de golpe o desaparece, y
    /// esconderse si otra ventana queda por delante.
    func update(windows: [SeenWindow], dt: CGFloat) {
        if suspended { return }
        for item in items where !item.dragging {
            var host: Int? = nil   // índice de su ventana en el orden de delante a atrás
            if item.attachedTo == Yard.onDock {
                // Encima del Dock: se ve cuando el Dock se ve.
                if let d = dock, let f = d.frame, let sy = d.surfaceY(atX: f.minX + item.offsetX) {
                    let target = CGPoint(x: f.minX + item.offsetX, y: sy - 2)
                    if hypot(target.x - item.bottomCenter.x, target.y - item.bottomCenter.y) > 0.5 { item.setBottomCenter(target) }
                    item.show()
                } else {
                    item.hide()
                }
                continue
            }
            if let id = item.attachedTo {
                if let i = windows.firstIndex(where: { $0.id == id }) {
                    host = i
                    let w = windows[i]
                    let target = CGPoint(x: w.rect.minX + item.offsetX, y: w.rect.maxY - 3)
                    let cur = item.bottomCenter
                    let d = hypot(target.x - cur.x, target.y - cur.y)
                    if d > 0.5 {
                        if d / max(dt, 1.0 / 60) > 1500 {
                            item.tumble(to: CGPoint(x: cur.x, y: groundY(atX: cur.x)))
                            save()
                            continue
                        }
                        item.setBottomCenter(target)
                    }
                } else if piles?.windowExists(id) == true {
                    item.hide()          // minimizada o en otro escritorio: vuelve con ella
                    continue
                } else {
                    item.tumble(to: CGPoint(x: item.bottomCenter.x, y: groundY(atX: item.bottomCenter.x)))
                    save()
                }
            }
            // ¿Lo tapa alguna ventana de las que tiene delante?
            let center = CGPoint(x: item.window.frame.midX, y: item.window.frame.minY + item.size.height * 0.45)
            let front = host.map { Array(windows[..<$0]) } ?? windows
            if front.contains(where: { !$0.isWidget && $0.rect.contains(center) }) { item.hide() } else { item.show() }
        }
    }

    /// Quita (con elfo) todo lo que dejó Copito en su trastada.
    func removeMischief() {
        for (i, item) in items.filter({ $0.mischief }).enumerated() {
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(i) * 1.2) { [weak self] in self?.dismiss(item) }
        }
    }

    /// Lo que hace el elfo con el muñeco o el árbol (lo pone AppDelegate).
    var onDismiss: ((YardItem, @escaping () -> Void) -> Void)?

    /// Lo quita de la lista sin elfo (deshielo): quien llama se ocupa de la animación.
    func detach(_ item: YardItem) {
        item.leaving = true
        item.window.ignoresMouseEvents = true
        items.removeAll { $0 === item }
        save()
    }

    /// Escondido entero (videollamadas, fuera de temporada).
    var suspended = false {
        didSet {
            guard suspended != oldValue else { return }
            if suspended { items.forEach { $0.hide() } }
        }
    }

    func dismiss(_ item: YardItem) {
        guard !item.leaving else { return }
        item.leaving = true
        item.window.ignoresMouseEvents = true
        items.removeAll { $0 === item }
        save()
        if let go = onDismiss {
            go(item) { item.window.orderOut(nil) }
        } else {
            item.window.orderOut(nil)
        }
    }

    func removeAll() {
        items.forEach { $0.window.orderOut(nil) }
        items = []
        save()
    }

    func save() {
        Prefs.d.set(items.map { ["kind": $0.kind.rawValue, "level": $0.level, "built": $0.built,
                                 "x": Double($0.bottomCenter.x), "mischief": $0.mischief] }, forKey: "yard")
    }

    /// Muñeco a medio montar más cerca de `p` al que le cabe otra bola encima.
    func partialSnowman(near p: CGPoint) -> YardItem? {
        items.filter { item in
            guard item.isPartial, !item.hidden else { return false }
            let f = item.window.frame
            return abs(p.x - f.midX) < max(34, f.width * 0.6) && p.y > f.minY && p.y < f.minY + item.nextBallHeight + 170
        }.min { abs($0.window.frame.midX - p.x) < abs($1.window.frame.midX - p.x) }
    }

    /// Bola soltada sin fuerza y sin muñeco debajo: es la base de uno nuevo y cae
    /// a la ventana, al Dock o al suelo que tenga debajo.
    func startSnowman(ballAt p: CGPoint) {
        guard groundRig != nil else { return }
        let item = YardItem(kind: .snowman)
        item.setBuilt(1, animated: false)
        item.setBottomCenter(CGPoint(x: p.x, y: p.y - (196 - 152.0) / 2 * Prefs.artScale))
        wire(item)
        items.append(item)
        item.window.orderFrontRegardless()
        place(item)
        item.setBuilt(1, animated: false)
        save()
    }

    /// Pone una bola más encima del muñeco a medio hacer.
    func stack(on item: YardItem) {
        item.setBuilt(item.built + 1, animated: true)
        Sounds.shared.play(item.built == 3 ? "chime" : "fluff", volume: 0.5)
        if item.built == 3 {
            Sounds.shared.play("pop", volume: 0.35, delay: 0.25)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { [weak item] in item?.wave() }
        }
        save()
    }

    func restore() {
        guard items.isEmpty, let saved = Prefs.d.array(forKey: "yard") as? [[String: Any]] else { return }
        for e in saved {
            guard let k = (e["kind"] as? String).flatMap(YardKind.init(rawValue:)) else { continue }
            let item = add(k, atX: (e["x"] as? Double).map { CGFloat($0) }, level: e["level"] as? Int ?? 0, animated: false)
            if k == .snowman, let b = e["built"] as? Int, b < 3 { item?.setBuilt(b, animated: false) }
            item?.mischief = e["mischief"] as? Bool ?? false
        }
        save()
    }

    /// Recoloca todo en el suelo (cambio de pantallas).
    func resettle() {
        for item in items where item.attachedTo == nil {
            // Si su pantalla ya no está (se ha desconectado), vuelve a la principal.
            var x = item.bottomCenter.x
            if !allRigs().contains(where: { x >= $0.frame.minX && x < $0.frame.maxX }), let r = groundRig {
                x = min(max(x, r.frame.minX + 60), r.frame.maxX - 60)
            }
            item.setBottomCenter(CGPoint(x: x, y: groundY(atX: x)))
        }
    }
}

// MARK: - Saludo en la nieve

func textPath(_ text: String, fontSize: CGFloat) -> CGPath {
    let base = NSFont.systemFont(ofSize: fontSize, weight: .heavy)
    let font = base.fontDescriptor.withDesign(.rounded).flatMap { NSFont(descriptor: $0, size: fontSize) } ?? base
    let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [.font: font]))
    let path = CGMutablePath()
    let runs = (CTLineGetGlyphRuns(line) as? [CTRun]) ?? []
    for run in runs {
        let attrs = CTRunGetAttributes(run) as NSDictionary
        guard let fontRef = attrs[kCTFontAttributeName as String] else { continue }
        let runFont = fontRef as! CTFont
        let count = CTRunGetGlyphCount(run)
        var glyphs = [CGGlyph](repeating: 0, count: count)
        var positions = [CGPoint](repeating: .zero, count: count)
        CTRunGetGlyphs(run, CFRange(location: 0, length: 0), &glyphs)
        CTRunGetPositions(run, CFRange(location: 0, length: 0), &positions)
        for i in 0..<count {
            // Los emojis de color no tienen contorno: se saltan.
            if let g = CTFontCreatePathForGlyph(runFont, glyphs[i], nil) {
                path.addPath(g, transform: CGAffineTransform(translationX: positions[i].x, y: positions[i].y))
            }
        }
    }
    return path
}

struct NoteImage {
    let image: CGImage
    let size: CGSize
}

/// Dibuja el texto con "nieve": un relleno suave y cientos de copitos sueltos
/// por dentro y por los bordes.
func makeNoteImage(_ text: String, maxWidth: CGFloat, scale: CGFloat) -> NoteImage? {
    var fontSize: CGFloat = 150
    var path = textPath(text, fontSize: fontSize)
    if path.isEmpty { return nil }
    if path.boundingBoxOfPath.width > maxWidth {
        fontSize *= maxWidth / path.boundingBoxOfPath.width
        path = textPath(text, fontSize: fontSize)
    }
    let bb = path.boundingBoxOfPath
    let margin: CGFloat = 24
    let size = CGSize(width: bb.width + margin * 2, height: bb.height + margin * 2)
    guard let ctx = CGContext(data: nil, width: Int(size.width * scale), height: Int(size.height * scale),
                              bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                              bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
    else { return nil }
    ctx.scaleBy(x: scale, y: scale)
    ctx.translateBy(x: margin - bb.minX, y: margin - bb.minY)

    // Sombra suave para que se lea también sobre fondos claros.
    ctx.setShadow(offset: CGSize(width: 0, height: -2), blur: 8,
                  color: CGColor(red: 0.05, green: 0.1, blue: 0.25, alpha: 0.35))
    ctx.addPath(path)
    ctx.setFillColor(CGColor(red: 0.95, green: 0.97, blue: 1, alpha: 0.75))
    ctx.fillPath()
    ctx.setShadow(offset: .zero, blur: 0, color: nil)

    let n = Int(min(9000, bb.width * bb.height / 9))
    for _ in 0..<n {
        let p = CGPoint(x: CGFloat.random(in: (bb.minX - 5)...(bb.maxX + 5)),
                        y: CGFloat.random(in: (bb.minY - 5)...(bb.maxY + 5)))
        let inside = path.contains(p)
        if !inside {
            // Bordes deshilachados: algunos copos justo fuera de la letra.
            let near = path.contains(CGPoint(x: p.x + 3, y: p.y)) || path.contains(CGPoint(x: p.x - 3, y: p.y))
                || path.contains(CGPoint(x: p.x, y: p.y + 3)) || path.contains(CGPoint(x: p.x, y: p.y - 3))
            if !near || Bool.random() { continue }
        }
        let r = CGFloat.random(in: 0.8...(inside ? 3.2 : 1.8))
        ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: CGFloat.random(in: 0.55...1)))
        ctx.fillEllipse(in: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2))
    }
    guard let img = ctx.makeImage() else { return nil }
    return NoteImage(image: img, size: size)
}

/// Saludo del día según la fecha. Fuera de diciembre y del 1 al 6 de enero, nada.
func seasonalGreeting(_ date: Date = copitoToday()) -> String? {
    let c = Calendar.current.dateComponents([.year, .month, .day], from: date)
    guard let m = c.month, let d = c.day, let y = c.year else { return nil }
    switch (m, d) {
    case (12, 24): return L("Feliz Nochebuena", "Happy Christmas Eve")
    case (12, 25): return L("Feliz Navidad", "Merry Christmas")
    case (12, 28): return L("¡Inocente!", "Gotcha!")
    case (12, 31): return L("Feliz Nochevieja", "Happy New Year's Eve")
    case (1, 1...4): return L("Feliz \(y)", "Happy \(y)")
    case (1, 5), (1, 6): return L("Felices Reyes", "Happy Epiphany")
    case (12, _):
        let hellos = [L("Feliz Navidad", "Merry Christmas"), L("Merry Christmas", "Feliz Navidad"), "Joyeux Noël", "Buon Natale",
                      "Frohe Weihnachten", L("Bon Nadal", "Feliz Natal"), L("Bo Nadal", "Vrolijk kerstfeest"), L("Eguberri on", "Wesołych Świąt")]
        return hellos[d % hellos.count]
    default: return nil
    }
}

/// Lo que esconde el saludo al hacer clic. Van saliendo por turnos.
enum EasterEgg {
    case reading(ref: String, text: String)
    case link(title: String, teaser: String, url: String)
}

// King James Version (public domain).
let easterEggsEN: [EasterEgg] = [
    .reading(ref: "Luke 2:10-11",
             text: "And the angel said unto them, Fear not: for, behold, I bring you good tidings of great joy, which shall be to all people. For unto you is born this day in the city of David a Saviour, which is Christ the Lord."),
    .link(title: "The Christmas Truce of 1914",
          teaser: "In the middle of the First World War, soldiers from both sides climbed out of the trenches to wish each other a merry Christmas.",
          url: "https://en.wikipedia.org/wiki/Christmas_truce"),
    .reading(ref: "Luke 2:12",
             text: "And this shall be a sign unto you; Ye shall find the babe wrapped in swaddling clothes, lying in a manger."),
    .link(title: "Silent Night",
          teaser: "The world's best-known carol was first sung in 1818 in a small Austrian village, with just a guitar.",
          url: "https://en.wikipedia.org/wiki/Silent_Night"),
    .reading(ref: "Luke 2:14",
             text: "Glory to God in the highest, and on earth peace, good will toward men."),
    .link(title: "A Christmas Carol, by Dickens",
          teaser: "Dickens wrote it in six weeks in 1843. Here it is, complete and free.",
          url: "https://www.gutenberg.org/ebooks/46"),
    .link(title: "Track Santa",
          teaser: "Since 1955, North America's air defense command has tracked Santa live every Christmas Eve.",
          url: "https://www.noradsanta.org"),
]

// Reina-Valera 1909 (dominio público).
let easterEggsES: [EasterEgg] = [
    .reading(ref: "Lucas 2, 10-11",
             text: "Mas el ángel les dijo: No temáis; porque he aquí os doy nuevas de gran gozo, que será para todo el pueblo: Que os ha nacido hoy, en la ciudad de David, un Salvador, que es CRISTO el Señor."),
    .link(title: "La tregua de Navidad de 1914",
          teaser: "En plena Primera Guerra Mundial, soldados de los dos bandos salieron de las trincheras para felicitarse la Navidad.",
          url: "https://es.wikipedia.org/wiki/Tregua_de_Navidad"),
    .reading(ref: "Lucas 2, 12",
             text: "Y esto os será por señal: hallaréis al niño envuelto en pañales, echado en un pesebre."),
    .link(title: "Noche de paz",
          teaser: "El villancico más conocido del mundo se estrenó en 1818 en un pueblo de Austria, acompañado solo con guitarra.",
          url: "https://es.wikipedia.org/wiki/Noche_de_paz"),
    .reading(ref: "Lucas 2, 14",
             text: "Gloria en las alturas a Dios, y en la tierra paz, buena voluntad para con los hombres."),
    .link(title: "Cuento de Navidad, de Dickens",
          teaser: "Dickens lo escribió en seis semanas en 1843. Aquí está entero y gratis (en inglés).",
          url: "https://www.gutenberg.org/ebooks/46"),
    .link(title: "Sigue a Papá Noel",
          teaser: "Desde 1955, el mando de defensa aérea de Norteamérica sigue a Papá Noel en directo cada Nochebuena.",
          url: "https://www.noradsanta.org"),
]

var easterEggs: [EasterEgg] { spanishUI ? easterEggsES : easterEggsEN }

var lucas2URL: String { L("https://www.bible.com/bible/147/LUK.2.RVES", "https://www.bible.com/bible/1/LUK.2.KJV") }

final class NoteController {
    private var window: OverlayWindow?
    private var layer: CALayer?
    private var meltWork: DispatchWorkItem?
    var onClick: (() -> Void)?

    func show(_ text: String, on rig: ScreenRig) {
        hideNow()
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        let scale = rig.screen.backingScaleFactor
        guard let note = makeNoteImage(text, maxWidth: rig.frame.width * 0.7, scale: scale) else { return }

        // Una ventanita propia del tamaño del saludo: es lo único de Copito que recibe clics.
        let origin = CGPoint(x: rig.frame.midX - note.size.width / 2, y: rig.frame.minY + rig.frame.height * 0.3 - note.size.height / 2)
        let view = ClickHostView(frame: NSRect(origin: .zero, size: note.size))
        let win = OverlayWindow(frame: CGRect(origin: origin, size: note.size), level: groundLevel, host: view)
        win.ignoresMouseEvents = false
        view.onClick = { [weak self] p in
            self?.sparkle(at: p)
            self?.onClick?()
        }

        let l = CALayer()
        l.contents = note.image
        l.contentsScale = scale
        l.frame = view.root.bounds

        // Aparece como si alguien la escribiera: una máscara que barre de izquierda a derecha.
        let mask = CAGradientLayer()
        mask.frame = l.bounds
        mask.startPoint = CGPoint(x: 0, y: 0.5)
        mask.endPoint = CGPoint(x: 1, y: 0.5)
        mask.colors = [CGColor(gray: 0, alpha: 1), CGColor(gray: 0, alpha: 0)]
        mask.locations = [1.0, 1.15]
        l.mask = mask
        view.root.addSublayer(l)
        layer = l
        window = win
        win.orderFrontRegardless()

        CATransaction.begin()
        CATransaction.setCompletionBlock { [weak l] in l?.mask = nil }
        let sweep = CABasicAnimation(keyPath: "locations")
        sweep.fromValue = [-0.15, 0.0]
        sweep.toValue = [1.0, 1.15]
        sweep.duration = 4.5
        sweep.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        mask.add(sweep, forKey: "write")
        CATransaction.commit()

        shownText = text
    }

    /// Texto que hay ahora en el escritorio (nil si no hay saludo).
    private(set) var shownText: String?

    /// Chispitas al hacer clic en el saludo.
    private func sparkle(at p: CGPoint) {
        guard let root = layer?.superlayer else { return }
        var dots: [CALayer] = []
        CATransaction.begin()
        CATransaction.setCompletionBlock { dots.forEach { $0.removeFromSuperlayer() } }
        for i in 0..<10 {
            let d = CALayer()
            let s = CGFloat.random(in: 3...6)
            d.bounds = CGRect(x: 0, y: 0, width: s, height: s)
            d.cornerRadius = s / 2
            d.backgroundColor = i % 3 == 0 ? CGColor(red: 1, green: 0.86, blue: 0.45, alpha: 1) : snowWhite
            d.position = p
            root.addSublayer(d)
            dots.append(d)
            let a = CGFloat(i) / 10 * 2 * .pi
            let end = CGPoint(x: p.x + cos(a) * CGFloat.random(in: 20...45), y: p.y + sin(a) * CGFloat.random(in: 20...45))
            let move = CABasicAnimation(keyPath: "position")
            move.fromValue = NSValue(point: p)
            move.toValue = NSValue(point: end)
            move.timingFunction = CAMediaTimingFunction(name: .easeOut)
            let fade = CABasicAnimation(keyPath: "opacity")
            fade.fromValue = 1
            fade.toValue = 0
            let g = CAAnimationGroup()
            g.animations = [move, fade]
            g.duration = 0.6
            d.position = end
            d.opacity = 0
            d.add(g, forKey: "sparkle")
        }
        CATransaction.commit()
    }

    func melt() {
        guard let l = layer, let win = window else { return }
        shownText = nil
        layer = nil
        window = nil
        win.ignoresMouseEvents = true
        CATransaction.begin()
        CATransaction.setCompletionBlock { l.removeFromSuperlayer(); win.orderOut(nil) }
        let fade = CABasicAnimation(keyPath: "opacity")
        fade.fromValue = 1
        fade.toValue = 0
        let sink = CABasicAnimation(keyPath: "transform")
        sink.toValue = NSValue(caTransform3D: CATransform3DConcat(CATransform3DMakeScale(1.02, 0.88, 1),
                                                                  CATransform3DMakeTranslation(0, -8, 0)))
        let g = CAAnimationGroup()
        g.animations = [fade, sink]
        g.duration = 25
        g.timingFunction = CAMediaTimingFunction(name: .easeIn)
        l.opacity = 0
        l.add(g, forKey: "melt")
        CATransaction.commit()
    }

    func hideNow() {
        shownText = nil
        meltWork?.cancel()
        meltWork = nil
        layer?.removeFromSuperlayer()
        layer = nil
        window?.orderOut(nil)
        window = nil
    }
}

// MARK: - App

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var statusItem: NSStatusItem!
    private let fullMenu = NSMenu()
    private let popover = NSPopover()
    private lazy var panelModel = PanelModel { [unowned self] in self.buildPanel() }
    private var rigs: [ScreenRig] = []
    private let piles = PileManager()
    private let note = NoteController()
    private let visitors = Visitors()
    private var ground: GroundSnow?
    /// Nieve del suelo en las demás pantallas (sin quitanieves: se queda en una capa fina).
    private var extraGrounds: [GroundSnow] = []
    private var dockSnow: DockSnow?
    private let balls = SnowballPile()
    private var plowBusy = false
    private var lastGroundTick = CACurrentMediaTime()
    private var heldBall: CALayer?
    private let yard = Yard()
    private var screensAsleep = false
    private var powerSource: CFRunLoopSource?
    private var tickTimer: Timer?
    /// Tras un clic se miran las ventanas más a menudo un momento: al soltar el botón
    /// rojo la ventana se cierra y su nieve tiene que caer ya.
    private var fastUntil: CFTimeInterval = 0
    private var lastTickAt: CFTimeInterval = 0
    private var mouseMonitor: Any?
    private var currentRate: Float = 0
    private var specialWork: DispatchWorkItem?
    private var clockTimer: Timer?
    private var shownGreeting: String?
    private var occlusionKnown = false
    private var frost: Frost?
    private var icicles: MenuBarIcicles?
    private let welcome = Welcome()
    private let presents = AdventPresents()
    private let mascot = CopitoMascot()

    /// Hoy hay una trastada de Copito sin deshacer.
    private var mischiefActive: Bool {
        Prefs.d.string(forKey: "mischiefDay") == todayKey() && !Prefs.d.bool(forKey: "mischiefUndone")
    }
    private var mischiefKind: MischiefKind? {
        mischiefActive ? MischiefKind(rawValue: Prefs.d.string(forKey: "mischiefKind") ?? "") : nil
    }
    private var stormActive: Bool {
        [.storm, .chaos].contains(mischiefKind) && Prefs.d.double(forKey: "stormUntil") > Date().timeIntervalSince1970
    }
    // Pausas automáticas.
    private var workPaused = false          // videollamada o presentación: se esconde todo
    private var powerPaused = false         // batería por debajo del 20 %
    private var coverPaused = false         // ventanas tapando todo el escritorio
    private var lastBusyAt: CFTimeInterval = -1000
    private var pauseTimer: Timer?
    private var thawing = false
    private var lastMove: (t: CFTimeInterval, p: CGPoint)?
    private var lastFlurry: CFTimeInterval = 0

    /// Fuera de temporada (de Reyes al 1 de diciembre) Copito duerme.
    private var seasonAsleep: Bool { !inSeason() && !Prefs.offSeasonOverride }
    /// ¿Debe nevar ahora mismo?
    private var snowOn: Bool { Prefs.enabled && !seasonAsleep && !workPaused && !powerPaused && !coverPaused && !groundFullscreen }
    /// ¿Se esconde todo, nieve acumulada y jardín incluidos?
    /// Pantallas que ahora mismo enseñan un espacio a pantalla completa (ahí no se pinta nada).
    private var fullscreenDisplays: Set<CGDirectDisplayID> = []
    /// ¿La pantalla del suelo (bolas, muñecos, regalos, Copito) está a pantalla completa?
    private var groundFullscreen: Bool {
        guard let screen = yard.groundRig?.screen ?? mainRig?.screen else { return false }
        return fullscreenDisplays.contains(screen.displayID)
    }
    private var hideAll: Bool { workPaused || (seasonAsleep && !thawing) || groundFullscreen }

    func applicationDidFinishLaunching(_ notification: Notification) {
        Prefs.registerDefaults()
        DiagLog.note("arranca Copito \(AppVersion.full), \(NSScreen.screens.count) pantalla(s), espacios=[\(SpaceInfo.summary)]")
        let updated = AppVersion.checkUpdated()
        NSApp.setActivationPolicy(.accessory)   // sin icono en el Dock
        setupStatusItem()
        observeSystem()
        // El fondo de pantalla solo cambia si el usuario lo elige en el menú.
        // Si una versión anterior lo puso desde dentro de la app, pasarlo a la copia estable.
        Wallpapers.migrate()
        note.onClick = { [weak self] in self?.greetingClicked() }
        presents.onOpen = { [weak self] day in self?.openPresent(day) }
        presents.onReopen = { [weak self] day in self?.presentAdvent(day) }
        mascot.onClick = { [weak self] in self?.mascotClicked() }
        balls.view.onGrab = { [weak self] p in self?.grabBall(at: p) ?? false }
        balls.view.onDrag = { [weak self] p in self?.dragBall(to: p) }
        balls.view.onRelease = { [weak self] p, v in self?.throwBall(from: p, velocity: v) }
        // Escuchar el ratón en todo el sistema (solo clics y arrastres, no pide permisos):
        // así la nieve reacciona en el momento en vez de esperar a la siguiente vuelta.
        mouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .leftMouseUp, .leftMouseDragged, .mouseMoved]) { [weak self] e in
            self?.mouseEvent(e)
        }
        rebuildRigs()
        if inSeason() { Prefs.offSeasonOverride = false }
        checkPauses()
        let pt = Timer(timeInterval: 4, repeats: true) { [weak self] _ in self?.checkPauses() }
        pt.tolerance = 1
        RunLoop.main.add(pt, forMode: .common)
        pauseTimer = pt
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { self.maybeShowDailyNote() }
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { self.checkSeason() }
        welcome.statusFrame = { [weak self] in self?.statusItem.button?.window?.frame }
        if !Prefs.welcomeDone && !seasonAsleep {
            DispatchQueue.main.asyncAfter(deadline: .now() + 5) { [weak self] in
                guard let self, let rig = self.mainRig, !Prefs.welcomeDone else { return }
                self.welcome.start(on: rig)
            }
        } else if updated && !seasonAsleep {
            // Recién actualizado: una burbuja junto al copo con la versión nueva.
            DispatchQueue.main.asyncAfter(deadline: .now() + 6) { [weak self] in
                guard let self, let rig = self.mainRig else { return }
                self.welcome.announce(L(
                    "¡Copito se ha actualizado a la versión \(AppVersion.short)! Las novedades están en el menú del copo (clic derecho), en «Novedades».",
                    "Copito has been updated to version \(AppVersion.short)! See what's new in the snowflake menu (right-click), under \"What's New\"."), on: rig)
            }
        }
        // Cada 10 minutos: ¿ha llegado Nochebuena? ¿toca saludo nuevo?
        let t = Timer(timeInterval: 600, repeats: true) { [weak self] _ in
            self?.checkSeason()
            self?.refresh()
            self?.maybeShowDailyNote()
            self?.maybeVisit()
        }
        // Una primera visita poco después de arrancar, si es temporada.
        DispatchQueue.main.asyncAfter(deadline: .now() + 25) { self.maybeVisit(first: true) }
        t.tolerance = 60
        RunLoop.main.add(t, forMode: .common)
        clockTimer = t
    }

    // MARK: Pantallas

    private func rebuildRigs() {
        note.hideNow()
        piles.clearAll()
        for r in rigs {
            NotificationCenter.default.removeObserver(self, name: NSWindow.didChangeOcclusionStateNotification, object: r.ground)
            NotificationCenter.default.removeObserver(self, name: NSWindow.didChangeOcclusionStateNotification, object: r.top)
            r.hide()
        }
        rigs = NSScreen.screens.map { ScreenRig(screen: $0) }
        piles.rigs = rigs
        for r in rigs {
            for w in [r.ground, r.top] {
                NotificationCenter.default.addObserver(self, selector: #selector(stateChanged),
                                                       name: NSWindow.didChangeOcclusionStateNotification, object: w)
            }
        }
        ground?.remove()
        ground = nil
        extraGrounds.forEach { $0.remove() }
        extraGrounds = []
        dockSnow?.remove()
        dockSnow = nil
        frost?.remove()
        frost = nil
        icicles?.remove()
        icicles = nil
        if let rig = mainRig {
            frost = Frost(rig: rig)
            // Los de la barra de menús quedaban sobre el fondo de pantalla: solo en ventanas.
            ground = GroundSnow(rig: rig)
            dockSnow = DockSnow(rig: rig)
            yard.dock = dockSnow
            balls.attach(to: rig)
            yard.groundRig = rig
            yard.allRigs = { [weak self] in self?.rigs ?? [] }
            extraGrounds = rigs.filter { $0 !== rig }.map { GroundSnow(rig: $0) }
            yard.onDismiss = { [weak self] item, done in
                guard let self else { done(); return }
                // El elfo va a la pantalla donde está el muñeco o el árbol, no siempre a la principal.
                let f = item.window.frame
                let where_ = self.rig(at: CGPoint(x: f.midX, y: f.minY + 4)) ?? rig
                if item.kind == .snowman { self.visitors.melt(item, in: where_, done: done) }
                else { self.visitors.chop(item, in: where_, done: done) }
            }
            yard.piles = piles
            yard.groundBaseY = { [weak self] in self?.ground?.baseY ?? 0 }
            if yard.items.isEmpty { yard.restore() } else { yard.resettle() }
        }
        applyVisibility()
        refresh()
        DispatchQueue.main.async { self.maybeShowDailyNote() }
        dlog("rigs=\(rigs.count) screens=\(NSScreen.screens.map { $0.frame })")
        if debugEnabled {
            // Borde rojo para ver si la ventana llega a la pantalla.
            for r in rigs {
                r.top.host.root.borderColor = CGColor(red: 1, green: 0, blue: 0, alpha: 1)
                r.top.host.root.borderWidth = 6
                let probe = CALayer()
                probe.backgroundColor = CGColor(red: 1, green: 0, blue: 0, alpha: 0.8)
                probe.frame = CGRect(x: r.frame.width / 2 - 60, y: r.frame.height / 2 - 60, width: 120, height: 120)
                r.top.host.root.addSublayer(probe)
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) { self.dumpDebug() }
        }
    }

    private func dumpDebug() {
        for (i, r) in rigs.enumerated() {
            for (name, w) in [("ground", r.ground), ("top", r.top)] {
                let root = w.host.root
                dlog("rig\(i).\(name) num=\(w.windowNumber) visible=\(w.isVisible) activeSpace=\(w.isOnActiveSpace) alpha=\(w.alphaValue) opaque=\(w.isOpaque) frame=\(w.frame) contentView=\(String(describing: w.contentView === w.host)) viewLayer=\(w.host.layer === root) wantsLayer=\(w.host.wantsLayer) rootBounds=\(root.bounds) rootSuper=\(root.superlayer != nil) sublayers=\(root.sublayers?.count ?? 0) hidden=\(root.isHidden) opacity=\(root.opacity)")
            }
            dlog("rig\(i) emitter birthRate=\(r.field.layer.birthRate) cells=\(r.field.layer.emitterCells?.count ?? 0) frame=\(r.field.layer.frame) super=\(r.field.layer.superlayer != nil) caps=\(r.caps.sublayers?.count ?? 0)")
        }
        let pid = Int(ProcessInfo.processInfo.processIdentifier)
        if let list = CGWindowListCopyWindowInfo([.optionAll], kCGNullWindowID) as? [[String: Any]] {
            for w in list where (w[kCGWindowOwnerPID as String] as? Int) == pid {
                dlog("cgwindow num=\(w[kCGWindowNumber as String] ?? "?") layer=\(w[kCGWindowLayer as String] ?? "?") onscreen=\(w[kCGWindowIsOnscreen as String] ?? "?") alpha=\(w[kCGWindowAlpha as String] ?? "?") bounds=\(w[kCGWindowBounds as String] ?? "?") sharing=\(w[kCGWindowSharingState as String] ?? "?")")
            }
        }
    }

    private func applyVisibility() {
        if hideAll {
            rigs.forEach { $0.hide() }
            yard.suspended = true
            balls.hide()
            note.hideNow()
            presents.hide()
            mascot.hide()
            return
        }
        let wasSuspended = yard.suspended
        yard.suspended = false
        if wasSuspended { DispatchQueue.main.async { self.maybeShowDailyNote() } }
        if wasSuspended { balls.layout(); yard.update(windows: piles.lastWindows, dt: 0) }
        let needed = snowOn || piles.hasSnow || Prefs.enabled
        for r in rigs {
            if needed && !fullscreenDisplays.contains(r.screen.displayID) { r.show() } else { r.hide() }
        }
    }

    /// Pantallas que ahora enseñan un espacio a pantalla completa.
    /// Primero se pregunta a macOS qué espacio hay en cada pantalla (tipo 4 = pantalla completa);
    /// si esa función no existe, se mira si una ventana ocupa la pantalla entera
    /// (o todo menos la franja de la muesca, en los Mac que la tienen).
    private func detectFullscreen() -> Set<CGDirectDisplayID> {
        // Las dos formas a la vez: si una falla en alguna versión de macOS, la otra lo cubre.
        var result = SpaceInfo.fullscreenDisplays() ?? []
        result.formUnion(fullscreenByWindows())
        return result
    }

    private func fullscreenByWindows() -> Set<CGDirectDisplayID> {
        guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]],
              let primary = NSScreen.screens.first else { return [] }
        let me = Int(ProcessInfo.processInfo.processIdentifier)
        var result: Set<CGDirectDisplayID> = []
        for w in list {
            guard (w[kCGWindowLayer as String] as? Int) == 0,
                  (w[kCGWindowOwnerPID as String] as? Int) != me,
                  (w[kCGWindowAlpha as String] as? Double ?? 1) > 0.5,
                  let bd = w[kCGWindowBounds as String] as? NSDictionary,
                  let cg = CGRect(dictionaryRepresentation: bd as CFDictionary) else { continue }
            for screen in NSScreen.screens {
                // Coordenadas de CoreGraphics: origen arriba a la izquierda de la pantalla principal.
                let f = screen.frame
                let top = primary.frame.maxY - f.maxY
                let notch = screen.safeAreaInsets.top
                let full = abs(cg.minY - top) < 2 && abs(cg.height - f.height) < 2
                let belowNotch = notch > 0 && abs(cg.minY - (top + notch)) < 2 && abs(cg.height - (f.height - notch)) < 2
                if abs(cg.minX - f.minX) < 2, abs(cg.width - f.width) < 2, full || belowNotch {
                    result.insert(screen.displayID)
                }
            }
        }
        return result
    }

    @objc private func activeSpaceChanged() {
        spaceChanged()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
            guard let self else { return }
            DiagLog.note("cambio de escritorio: espacios=[\(SpaceInfo.summary)] ventanas=\(self.fullscreenByWindows().count) escondido=\(self.groundFullscreen)")
        }
    }

    /// Al cambiar de escritorio (o de app): esconder lo que no pinta nada en un espacio a pantalla completa.
    @objc private func spaceChanged() {
        updateFullscreen()
        // La lista de ventanas a veces tarda un instante en ponerse al día tras el deslizamiento.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in self?.updateFullscreen() }
    }

    private func updateFullscreen() {
        let now = detectFullscreen()
        guard now != fullscreenDisplays else { return }
        let home = yard.groundRig?.screen.displayID ?? 0
        DiagLog.note("pantalla completa: \(now.count) de \(NSScreen.screens.count) pantallas, casa=\(now.contains(home)) espacios=[\(SpaceInfo.summary)] ventanas=\(fullscreenByWindows().count)")
        fullscreenDisplays = now
        applyVisibility()
        refresh()
    }

    /// Cuánto nieva según ajustes, batería, reposo y si la nieve se ve.
    @objc private func refresh() {
        let festive = isChristmasNight()
        for r in rigs where r.field.festive != festive {
            r.field.festive = festive
            r.field.reconfigure()
        }
        var rate: Float = snowOn && !screensAsleep ? Prefs.intensity.factor : 0
        // Trastada de la nevada: un rato de ventisca de verdad (no con ahorro de batería).
        if rate > 0 && stormActive && !savingPower() { rate = max(rate, Intensity.ventisca.factor * 1.9) }
        if savingPower() { rate *= 0.4 }
        currentRate = rate
        for r in rigs {
            // Sin comprobar si la ventana "se ve": con ventanas transparentes macOS puede
            // decir que no, y la nieve se quedaba a cero. Fuera de pantalla no se dibuja igualmente.
            let w = r.fieldWindow
            let visible = true
            r.field.setRate(rate)
            dlog("refresh rate=\(rate) visible=\(visible) occl=\(w.occlusionState.rawValue) onScreen=\(w.isVisible) frame=\(w.frame) level=\(w.level.rawValue)")
        }
        scheduleTick()
    }

    @objc private func stateChanged() {
        occlusionKnown = true
        DispatchQueue.main.async { self.refresh() }
    }

    // MARK: Montoncitos

    /// Cada cuánto se mira la lista de ventanas: rápido mientras hay un botón del
    /// ratón pulsado (puede haber una ventana arrastrándose) y lento si no.
    private func scheduleTick() {
        tickTimer?.invalidate()
        tickTimer = nil
        guard Prefs.accumulate, !screensAsleep, Prefs.enabled || piles.hasSnow else { return }
        let interval: TimeInterval
        let now = CACurrentMediaTime()
        if NSEvent.pressedMouseButtons != 0 { fastUntil = now + 0.8 }
        if now < fastUntil { interval = 1.0 / 30 }
        else if savingPower() { interval = 0.5 }
        else { interval = 0.2 }
        let t = Timer(timeInterval: interval, repeats: false) { [weak self] _ in self?.tick() }
        t.tolerance = interval * 0.3
        RunLoop.main.add(t, forMode: .common)
        tickTimer = t
    }

    private func mouseEvent(_ e: NSEvent) {
        if e.type == .mouseMoved || e.type == .leftMouseDragged { cursorMoved(NSEvent.mouseLocation) }
        if e.type == .mouseMoved { return }
        if e.type == .leftMouseUp, e.clickCount == 2 { plantIfOnSnow(at: NSEvent.mouseLocation) }
        if e.type == .leftMouseDown, visitors.hit(NSEvent.mouseLocation) { return }
        guard Prefs.accumulate, !screensAsleep, Prefs.enabled || piles.hasSnow else { return }
        let now = CACurrentMediaTime()
        fastUntil = now + 0.8
        switch e.type {
        case .leftMouseDragged:
            // Arrastrando una ventana: seguirla a la par, hasta 60 veces por segundo.
            if now - lastTickAt >= 1.0 / 60 { tick() }
        case .leftMouseUp:
            // Puede que acabe de cerrarse una ventana con el botón rojo: mirar ya.
            tick()
        default:
            scheduleTick()
        }
    }

    private func tick() {
        lastTickAt = CACurrentMediaTime()
        if debugEnabled { dlog("tick windows=\(visibleWindows().count) hasSnow=\(piles.hasSnow)") }
        let snowing = snowOn && currentRate > 0
        piles.tick(snowing: snowing, rate: currentRate)
        let now = CACurrentMediaTime()
        let gdt = CGFloat(min(1.0, now - lastGroundTick))
        lastGroundTick = now
        if let g = ground, !plowBusy {
            g.grow(dt: gdt, snowing: snowing, rate: currentRate)
            if g.amount >= 1 { runPlow() }
        }
        for g in extraGrounds {
            // Sin quitanieves en las otras pantallas: la nieve se queda en una capa fina.
            if snowing && g.amount >= 0.55 { continue }
            g.grow(dt: gdt, snowing: snowing, rate: currentRate)
        }
        dockSnow?.update(dt: gdt, snowing: snowing, rate: currentRate)
        frost?.update(dt: gdt, snowing: snowing, intensity: Prefs.intensity)
        icicles?.update(dt: gdt, snowing: snowing, melting: thawing ? 12 : 1)
        yard.update(windows: piles.lastWindows, dt: gdt)
        if !snowOn && !piles.hasSnow { applyVisibility() }
        scheduleTick()
    }

    // MARK: Nota

    private func todayKey() -> String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: copitoToday())
        return "\(c.year ?? 0)-\(c.month ?? 0)-\(c.day ?? 0)"
    }

    /// Pantalla "de casa": la principal (la de la barra de menús y, normalmente, el Dock).
    /// Antes era NSScreen.main, que cambia según dónde esté la ventana activa: Copito,
    /// los regalos y las trastadas saltaban de una pantalla a otra.
    private var mainRig: ScreenRig? {
        rigs.first { $0.screen == NSScreen.screens.first } ?? rigs.first
    }

    /// La pantalla en la que está un punto (o la de casa).
    private func rig(at p: CGPoint) -> ScreenRig? {
        rigs.first { $0.frame.contains(p) } ?? mainRig
    }

    /// Nieve del suelo de la pantalla en la que está un punto.
    private func groundSnow(at p: CGPoint) -> GroundSnow? {
        allGrounds.first { $0.rig.frame.contains(p) }
    }
    private var allGrounds: [GroundSnow] { (ground.map { [$0] } ?? []) + extraGrounds }

    /// El saludo personalizado, si hay; si no, el de la fecha.
    private func greeting() -> String? {
        if mischiefKind == .message || mischiefKind == .chaos {
            let msgs = mischiefMessages
            return msgs[Prefs.d.integer(forKey: "mischiefMessage") % msgs.count]
        }
        return Prefs.message.isEmpty ? seasonalGreeting() : Prefs.message
    }

    /// El saludo está siempre en el escritorio durante la temporada (menos en las pausas
    /// que lo esconden todo). Y en Adviento, los regalos.
    private func maybeShowDailyNote() {
        guard let rig = mainRig else { return }
        guard Prefs.enabled, !hideAll, !seasonAsleep, !screensAsleep else {
            if hideAll || seasonAsleep { note.hideNow(); presents.hide(); mascot.hide() }
            return
        }
        updateMischief()
        if let text = greeting() {
            if note.shownText != text { showGreeting(text, on: rig) }
        } else if note.shownText != nil {
            note.hideNow()
        }
        presents.update(on: rig)
    }

    // MARK: Copito y su trastada

    /// Cada mañana de temporada (o en el primer arranque del día, si el Mac estuvo apagado
    /// o dormido), Copito deja una trastada. Una al día: la fecha queda guardada.
    private func updateMischief() {
        guard let rig = mainRig else { return }
        let hour = Calendar.current.component(.hour, from: copitoToday())
        if Prefs.mischief, inSeason(), !thawing, hour >= 5, Prefs.d.string(forKey: "mischiefDay") != todayKey() {
            performMischief(on: rig)
            return
        }
        // Mismo día: Copito sentado junto a su obra, mientras no se deshaga.
        if Prefs.mischief && mischiefActive {
            if !mascot.visible {
                var x = (Prefs.d.object(forKey: "copitoX") as? Double).map { CGFloat($0) } ?? defaultMascotX(rig)
                if mascotUnderDock(x, rig) { x = defaultMascotX(rig) }
                mascot.sit(on: rig, atX: x)
            }
        } else if mascot.visible {
            mascot.hide()
        }
    }

    /// Dónde se sienta Copito: fuera del ancho del Dock (si está abajo, aunque se esconda),
    /// para que el Dock nunca lo tape. Primero a la derecha del Dock; si no cabe, a la izquierda.
    private func defaultMascotX(_ rig: ScreenRig) -> CGFloat {
        let vis = rig.screen.visibleFrame
        let w = 64 * Prefs.artScale
        guard DockLocator.atBottom else { return vis.minX + vis.width * 0.42 }
        let dock = dockSnow?.frame ?? DockLocator.estimatedFrame(on: rig.screen)
        if dock.maxX + 24 + w < vis.maxX - 10 { return dock.maxX + 24 }
        if dock.minX - 24 - w > vis.minX + 380 { return dock.minX - 24 - w }
        return vis.maxX - w - 16
    }

    /// ¿Esta x de Copito queda debajo del Dock?
    private func mascotUnderDock(_ x: CGFloat, _ rig: ScreenRig) -> Bool {
        guard DockLocator.atBottom else { return false }
        let dock = dockSnow?.frame ?? DockLocator.estimatedFrame(on: rig.screen)
        return x + 64 * Prefs.artScale > dock.minX - 4 && x < dock.maxX + 4
    }

    private func performMischief(on rig: ScreenRig, forced: Bool = false, kind wanted: MischiefKind? = nil) {
        // Las que tienen sentido hoy (la nevada no, si estamos ahorrando batería).
        // Las que tienen sentido hoy (la nevada no, si estamos ahorrando batería).
        let canStorm = !savingPower() && !powerPaused
        var options: [MischiefKind] = [.snowmen, .trees, .message]
        if canStorm { options += [.storm, .chaos] }
        let dayOfYear = Calendar.current.ordinality(of: .day, in: .year, for: copitoToday()) ?? 0
        let kind = wanted ?? (forced ? options.randomElement()! : options[dayOfYear % options.count])
        Prefs.d.set(todayKey(), forKey: "mischiefDay")
        Prefs.d.set(kind.rawValue, forKey: "mischiefKind")
        Prefs.d.set(false, forKey: "mischiefUndone")
        Prefs.d.removeObject(forKey: "copitoX")
        dlog("trastada: \(kind.rawValue)")
        // Cuanto más cerca de Navidad, más se le va la mano.
        let cal = Calendar.current, today = copitoToday()
        let extra = cal.component(.month, from: today) == 12 ? min(3, cal.component(.day, from: today) / 8) : 3
        var snowmen = 0, trees = 0
        switch kind {
        case .snowmen: snowmen = 6 + extra; trees = 2
        case .trees:   trees = 6 + extra; snowmen = 2
        case .storm:   snowmen = 3 + extra / 2; trees = 2
        case .message: snowmen = 3; trees = 2 + extra / 2
        case .chaos:   snowmen = 5 + extra; trees = 5 + extra
        }
        trees = min(trees, max(0, Yard.maxTrees - yard.trees))
        var plan: [YardKind] = Array(repeating: .snowman, count: snowmen) + Array(repeating: .tree, count: trees)
        plan.shuffle()
        let xs = mischiefSlots(plan.count, on: rig)
        for (i, what) in plan.enumerated() where i < xs.count {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8 + Double(i) * 0.45) { [weak self] in
                guard let self else { return }
                let lvl = what == .tree ? Int.random(in: 0...4) : 0
                guard let item = self.yard.add(what, atX: xs[i], level: lvl, animated: true) else { return }
                item.mischief = true
                self.yard.save()
            }
        }
        if kind == .storm || kind == .chaos {
            Prefs.d.set(Date().timeIntervalSince1970 + 25 * 60, forKey: "stormUntil")
            refresh()
            DispatchQueue.main.asyncAfter(deadline: .now() + 25 * 60 + 1) { [weak self] in self?.refresh() }
        }
        if kind == .message || kind == .chaos {
            Prefs.d.set(Int.random(in: 0..<mischiefMessages.count), forKey: "mischiefMessage")
            if let text = greeting() { showGreeting(text, on: rig) }
        }
        mascot.walkIn(on: rig, toX: defaultMascotX(rig))
    }

    /// Sitios repartidos por el suelo para la trastada: fuera del Dock y lejos de Copito.
    private func mischiefSlots(_ n: Int, on rig: ScreenRig) -> [CGFloat] {
        guard n > 0 else { return [] }
        let vis = rig.screen.visibleFrame
        var blocked: [ClosedRange<CGFloat>] = []
        if DockLocator.atBottom {
            let d = dockSnow?.frame ?? DockLocator.estimatedFrame(on: rig.screen)
            blocked.append((d.minX - 30)...(d.maxX + 30))
        }
        let mx = defaultMascotX(rig)
        blocked.append((mx - 50)...(mx + 64 * Prefs.artScale + 50))
        let step = max(40, 62 * Prefs.artScale)
        var free: [CGFloat] = []
        var x = vis.minX + 150          // a la izquierda están las bolas y los regalos
        while x < vis.maxX - 50 {
            if !blocked.contains(where: { $0.contains(x) }) { free.append(x) }
            x += step
        }
        // Si no cabe todo fuera del Dock, se aprovecha también lo de detrás.
        if free.count < n {
            x = vis.minX + 150
            while x < vis.maxX - 50 && free.count < n * 2 {
                if !free.contains(x) { free.append(x) }
                x += step
            }
        }
        free.shuffle()
        return free.prefix(n).map { $0 + CGFloat.random(in: -8...8) }.sorted()
    }

    /// Lo deja todo como estaba antes de la trastada.
    @objc private func undoMischief() {
        guard mischiefActive, let rig = mainRig else { return }
        let kind = mischiefKind
        Prefs.d.set(true, forKey: "mischiefUndone")
        switch kind {
        case nil: break
        default:
            yard.removeMischief()
            Prefs.d.set(0.0, forKey: "stormUntil"); refresh()
            if kind == .message || kind == .chaos {
                if let text = greeting() { showGreeting(text, on: rig) } else { note.hideNow() }
            }
        }
        mascot.walkOut(on: rig)
    }

    private func mascotClicked() {
        mascot.wave()
        let line = mischiefKind?.line ?? L("¡Hola! Soy Copito.", "Hi! I'm Copito.")
        mascot.showCard(text: line, canUndo: mischiefActive) { [weak self] in self?.undoMischief() }
    }

    @objc private func toggleMischief() {
        Prefs.mischief.toggle()
        if !Prefs.mischief, let rig = mainRig { mascot.walkOut(on: rig) }
        maybeShowDailyNote()
    }

    /// Volver a ver la trastada de hoy: se quita sin ruido y Copito la hace otra vez delante de ti.
    @objc private func replayMischief() {
        guard let rig = mainRig, let kind = mischiefKind else { return }
        for item in yard.items where item.mischief {
            yard.detach(item)
            item.window.orderOut(nil)
        }
        Prefs.d.set(0.0, forKey: "stormUntil")
        mascot.hide()
        refresh()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
            self?.performMischief(on: rig, kind: kind)
        }
    }

    /// Secreto para probar: hacer como si fuera otro día ("" vuelve al día real).
    private func simulateDay(_ mmdd: String) {
        if mmdd.isEmpty {
            Prefs.d.removeObject(forKey: "simulatedDay")
            Prefs.thawedYear = 0        // que el deshielo de verdad no se dé por hecho
        } else {
            Prefs.d.set(mmdd, forKey: "simulatedDay")
        }
        presents.reset()
        note.hideNow()
        checkSeason()
        maybeShowDailyNote()
    }

    /// Secreto para probar: otra trastada ya mismo (deshace la de hoy primero).
    @objc private func forceMischief() {
        guard let rig = mainRig else { return }
        if mischiefActive { undoMischief() }
        mascot.hide()
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in self?.performMischief(on: rig, forced: true) }
    }

    /// Se abre un regalo: su sorpresa y, si trae, su visita.
    private func openPresent(_ day: Int) {
        presentAdvent(day)
        guard Prefs.visitors, let rig = mainRig, let gift = adventDays[day - 1].gift else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { [weak self] in
            guard let self, !self.hideAll else { return }
            switch gift {
            case .santa: self.visitors.santa(on: rig)
            case .starfall: self.runSpecial(.starfall)
            case .elf: self.visitors.elf(piles: self.piles)
            }
        }
    }

    private func showGreeting(_ text: String, on rig: ScreenRig) {
        shownGreeting = text
        note.show(text, on: rig)
    }

    // MARK: Visitas

    /// Quién se deja ver según la fecha: Papá Noel hasta Navidad (en Nochebuena por la
    /// noche, a menudo), los Reyes del 26 al 6 de enero (la noche del 5, a menudo) y
    /// algún elfo por las ventanas nevadas durante toda la temporada.
    private func maybeVisit(first: Bool = false) {
        guard snowOn, Prefs.visitors, !screensAsleep, let rig = mainRig else { return }
        let c = Calendar.current.dateComponents([.month, .day, .hour], from: copitoToday())
        guard let m = c.month, let d = c.day, let h = c.hour else { return }
        let roll = Double.random(in: 0..<1)
        if m == 12 && d <= 25 {
            let chance = (d == 24 && h >= 20) || d == 25 ? 1.0 : (first ? 1.0 : 0.25)
            if roll < chance { visitors.santa(on: rig); return }
        }
        if (m == 12 && d >= 26) || (m == 1 && d <= 6) {
            let chance = (m == 1 && d == 5 && h >= 17) ? 1.0 : (first ? 1.0 : 0.25)
            if roll < chance { visitors.kings(on: rig); return }
        }
        // Gemínidas: las noches del 13 y el 14 de diciembre caen estrellas fugaces de verdad.
        if m == 12 && (d == 13 || d == 14) && (h >= 21 || h < 3) && Double.random(in: 0..<1) < 0.6 {
            visitors.meteorShower(on: rig, piles: piles, duration: 30)
        }
        if m == 12 || (m == 1 && d <= 6), Double.random(in: 0..<1) < 0.4 {
            visitors.elf(piles: piles)
        }
    }

    // MARK: Quitanieves y bolas

    @objc private func runPlow() {
        guard !plowBusy, let g = ground else { return }
        plowBusy = true
        visitors.plow(ground: g) { [weak self] n in
            self?.balls.add(n)
            for i in 0..<n { Sounds.shared.play("pop", volume: 0.4, pan: -0.85, delay: 0.12 * Double(i)) }
            self?.plowBusy = false
        }
    }

    private func grabBall(at p: CGPoint) -> Bool {
        guard let rig = ground?.rig, let start = balls.takeTop() else { return false }
        let l = CALayer()
        l.contents = loadSprite("snowball")
        l.contentsScale = 2
        l.bounds = CGRect(x: 0, y: 0, width: 32, height: 32)
        l.shadowColor = snowShadow
        l.shadowOpacity = 0.35
        l.shadowRadius = 3
        l.shadowOffset = CGSize(width: 0, height: -2)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        l.position = rig.local(start)
        rig.top.host.root.addSublayer(l)
        CATransaction.commit()
        heldBall = l
        dragBall(to: p)
        return true
    }

    private func dragBall(to p: CGPoint) {
        guard let l = heldBall, let rig = ground?.rig else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        l.position = rig.local(p)
        CATransaction.commit()
    }

    /// Vuelo de la bola: gravedad de verdad hasta que entra en una ventana, toca el
    /// suelo o sale de la pantalla. Ahí revienta.
    private func throwBall(from p: CGPoint, velocity: CGVector) {
        guard let l = heldBall, let rig = ground?.rig else { return }
        heldBall = nil
        var v = velocity
        let speed = hypot(v.dx, v.dy)
        if speed < 260 {
            build(with: l, at: p, in: rig)
            return
        }
        if speed > 3200 { v = CGVector(dx: v.dx / speed * 3200, dy: v.dy / speed * 3200) }
        if speed < 60 { v = CGVector(dx: 0, dy: -40) }        // soltada sin más: cae
        let gravity: CGFloat = 1100
        let floorY = (ground?.baseY ?? 0) + rig.frame.minY + 6
        // Las ventanas donde ya estaba al soltarla no cuentan: tiene que llegar a una.
        let windows = visibleWindows().filter { !$0.rect.contains(p) }

        var pos = p
        var points = [rig.local(p)]
        var hitWindow: SeenWindow?
        let dt: CGFloat = 1.0 / 120
        var steps = 0
        var vel = v
        while steps < 600 {
            steps += 1
            vel.dy -= gravity * dt
            pos.x += vel.dx * dt
            pos.y += vel.dy * dt
            if steps % 2 == 0 { points.append(rig.local(pos)) }
            if let w = windows.first(where: { $0.rect.contains(pos) }) { hitWindow = w; break }
            if pos.y <= floorY && vel.dy < 0 { break }
            if pos.x < rig.frame.minX - 40 || pos.x > rig.frame.maxX + 40 || pos.y < rig.frame.minY - 40 { break }
        }
        points.append(rig.local(pos))
        let duration = CFTimeInterval(CGFloat(steps) * dt)
        let impact = pos
        let impactVel = vel
        if speed >= 60 {
            Sounds.shared.play("whoosh", volume: Float(min(0.7, 0.2 + speed / 4000)),
                               pan: Sounds.pan(x: p.x - rig.frame.minX, width: rig.frame.width))
        }

        CATransaction.begin()
        CATransaction.setCompletionBlock { [weak self] in
            l.removeFromSuperlayer()
            self?.burst(at: impact, velocity: impactVel, window: hitWindow, in: rig)
        }
        let fly = CAKeyframeAnimation(keyPath: "position")
        fly.values = points.map { NSValue(point: $0) }
        fly.duration = duration
        let spin = CABasicAnimation(keyPath: "transform.rotation.z")
        spin.fromValue = 0
        spin.toValue = -v.dx / 300 * CGFloat(duration) * 4
        spin.duration = duration
        l.position = points.last!
        l.add(fly, forKey: "fly")
        l.add(spin, forKey: "spin")
        CATransaction.commit()
    }

    /// Bola soltada con suavidad: si hay un muñeco a medio hacer debajo, cae encima
    /// y se encaja; si no, empieza uno nuevo ahí.
    private func build(with l: CALayer, at p: CGPoint, in rig: ScreenRig) {
        guard let item = yard.partialSnowman(near: p) else {
            l.removeFromSuperlayer()
            yard.startSnowman(ballAt: p)
            Sounds.shared.play("thud", volume: 0.35, pan: Sounds.pan(x: p.x - rig.frame.minX, width: rig.frame.width))
            return
        }
        let f = item.window.frame
        let target = CGPoint(x: f.midX, y: f.minY + item.nextBallHeight)
        CATransaction.begin()
        CATransaction.setCompletionBlock { [weak self] in
            l.removeFromSuperlayer()
            self?.yard.stack(on: item)
        }
        let drop = CABasicAnimation(keyPath: "position")
        drop.fromValue = NSValue(point: rig.local(p))
        drop.toValue = NSValue(point: rig.local(target))
        drop.duration = 0.22
        drop.timingFunction = CAMediaTimingFunction(name: .easeIn)
        l.position = rig.local(target)
        l.add(drop, forKey: "drop")
        CATransaction.commit()
    }

    /// La bola revienta: trozos que saltan, polvo y, si ha dado en una ventana, un
    /// pegote que resbala y se deshace. Si da cerca de arriba, a la ventana se le cae la nieve.
    private func burst(at p: CGPoint, velocity v: CGVector, window: SeenWindow?, in rig: ScreenRig) {
        let local = rig.local(p)
        var items: [(CGPoint, CGVector)] = []
        for _ in 0..<16 {
            let a = CGFloat.random(in: 0...(2 * .pi))
            let s = CGFloat.random(in: 60...260)
            items.append((local, CGVector(dx: cos(a) * s - v.dx * 0.12, dy: abs(sin(a)) * s + 40)))
        }
        piles.flingChunks(items, in: rig, size: 3...8)
        piles.puff(in: rig, at: local, count: 8)
        let pan = Sounds.pan(x: local.x, width: rig.frame.width)
        Sounds.shared.play(window != nil ? "splat" : "thud", volume: 0.6, pan: pan)

        if let w = window {
            splat(at: local, in: rig)
            if p.y > w.rect.maxY - 60 {
                piles.knock(windowID: w.id, push: CGVector(dx: v.dx * 0.25, dy: 40))
            }
        } else if let g = ground, p.y <= rig.frame.minY + g.baseY + 12 {
            g.amount = min(1, g.amount + 0.03)
            g.redraw()
        }
    }

    /// Pegote de nieve en la ventana: se queda un momento, resbala y se deshace.
    private func splat(at p: CGPoint, in rig: ScreenRig) {
        let path = CGMutablePath()
        let n = 14
        for i in 0...n {
            let a = CGFloat(i) / CGFloat(n) * 2 * .pi
            let r = (i % 2 == 0 ? CGFloat.random(in: 13...19) : CGFloat.random(in: 7...11))
            let pt = CGPoint(x: cos(a) * r, y: sin(a) * r)
            if i == 0 { path.move(to: pt) } else { path.addLine(to: pt) }
        }
        path.closeSubpath()
        let blob = CAShapeLayer()
        blob.path = path
        blob.fillColor = snowWhite
        blob.shadowColor = snowShadow
        blob.shadowOpacity = 0.3
        blob.shadowRadius = 2
        blob.shadowOffset = CGSize(width: 0, height: -1)
        blob.position = p
        rig.caps.addSublayer(blob)

        CATransaction.begin()
        CATransaction.setCompletionBlock { blob.removeFromSuperlayer() }
        let squash = CAKeyframeAnimation(keyPath: "transform.scale")
        squash.values = [0.3, 1.15, 1]
        squash.keyTimes = [0, 0.4, 1]
        squash.duration = 0.25
        let slide = CABasicAnimation(keyPath: "position.y")
        slide.fromValue = p.y
        slide.toValue = p.y - 45
        slide.beginTime = CACurrentMediaTime() + 1.0
        slide.duration = 2.6
        slide.timingFunction = CAMediaTimingFunction(name: .easeIn)
        slide.fillMode = .backwards
        let fade = CABasicAnimation(keyPath: "opacity")
        fade.fromValue = 1
        fade.toValue = 0
        fade.beginTime = CACurrentMediaTime() + 2.4
        fade.duration = 1.2
        fade.fillMode = .backwards
        blob.position = CGPoint(x: p.x, y: p.y - 45)
        blob.opacity = 0
        blob.add(squash, forKey: "squash")
        blob.add(slide, forKey: "slide")
        blob.add(fade, forKey: "fade")
        CATransaction.commit()
    }

    @objc private func visitSanta() { if let rig = mainRig { visitors.santa(on: rig) } }
    @objc private func visitKings() { if let rig = mainRig { visitors.kings(on: rig) } }
    @objc private func visitElf() { visitors.elf(piles: piles) }

    @objc private func toggleVisitors() { Prefs.visitors.toggle() }
    @objc private func toggleSounds() { Prefs.sounds.toggle() }

    @objc private func makeSnowman() {
        guard balls.count >= 3 else { return }
        balls.count -= 3
        balls.layout()
        yard.add(.snowman, animated: true)
    }
    /// El ratón sopla: rápido levanta nieve, despacio por el suelo deja surco; limpia la
    /// escarcha de las esquinas y rompe los carámbanos que toca.
    private func cursorMoved(_ p: CGPoint) {
        guard !hideAll, !screensAsleep else { return }
        let now = CACurrentMediaTime()
        guard let last = lastMove else { lastMove = (now, p); return }
        let dt = now - last.t
        guard dt >= 1.0 / 45 else { return }
        lastMove = (now, p)
        frost?.wipe(at: p)
        if Prefs.icicles { piles.touchIcicles(at: p) }
        guard let g = groundSnow(at: p), dt < 0.25 else { return }
        let rig = g.rig
        let v = CGVector(dx: (p.x - last.p.x) / CGFloat(dt), dy: (p.y - last.p.y) / CGFloat(dt))
        let speed = hypot(v.dx, v.dy)
        let l = rig.local(p)
        if g.amount > 0.1, l.y < g.baseY + g.height(at: l.x) + 4, speed < 1600 {
            g.carve(atX: l.x)
        }
        if snowOn, speed > 2200, now - lastFlurry > 0.09 {
            lastFlurry = now
            var items: [(CGPoint, CGVector)] = []
            for _ in 0..<7 {
                items.append((CGPoint(x: l.x + CGFloat.random(in: -8...8), y: l.y + CGFloat.random(in: -8...8)),
                              CGVector(dx: v.dx * CGFloat.random(in: 0.12...0.3) + CGFloat.random(in: -40...40),
                                       dy: v.dy * CGFloat.random(in: 0.12...0.3) + CGFloat.random(in: 10...90))))
            }
            piles.flingChunks(items, in: rig, size: 1.2...2.6)
        }
    }

    // MARK: Pausas y temporada

    /// Cada 4 segundos: ¿videollamada o presentación? ¿batería baja? ¿escritorio tapado?
    private func checkPauses() {
        let now = CACurrentMediaTime()
        var work = false
        if Prefs.autoPause {
            if microphoneInUse() || isPresenting() { lastBusyAt = now }
            work = now - lastBusyAt < 20      // se queda en pausa 20 s después de colgar
        }
        let power = Prefs.batterySaver && isOnBattery() && (batteryLevel() ?? 1) < 0.2
        let cover = desktopCovered()
        updateFullscreen()
        guard work != workPaused || power != powerPaused || cover != coverPaused else { return }
        dlog("pausas work=\(work) power=\(power) cover=\(cover)")
        workPaused = work
        powerPaused = power
        coverPaused = cover
        applyVisibility()
        refresh()
    }

    /// Keynote o PowerPoint delante y con una ventana a pantalla completa: está presentando.
    private func isPresenting() -> Bool {
        guard let app = NSWorkspace.shared.frontmostApplication,
              ["com.apple.iWork.Keynote", "com.microsoft.Powerpoint"].contains(app.bundleIdentifier ?? ""),
              let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]]
        else { return false }
        let pid = Int(app.processIdentifier)
        for w in list where (w[kCGWindowOwnerPID as String] as? Int) == pid {
            guard let bd = w[kCGWindowBounds as String] as? NSDictionary,
                  let cg = CGRect(dictionaryRepresentation: bd as CFDictionary) else { continue }
            if NSScreen.screens.contains(where: { $0.frame.width <= cg.width + 2 && $0.frame.height <= cg.height + 2 }) { return true }
        }
        return false
    }

    /// ¿Las ventanas tapan prácticamente todo el escritorio de la pantalla principal?
    private func desktopCovered() -> Bool {
        guard let screen = NSScreen.screens.first else { return false }
        let wins = piles.lastWindows.filter { !$0.isWidget }
        guard !wins.isEmpty else { return false }
        let f = screen.visibleFrame
        var covered = 0, total = 0
        for i in 0..<12 {
            for j in 0..<8 {
                let p = CGPoint(x: f.minX + f.width * (CGFloat(i) + 0.5) / 12, y: f.minY + f.height * (CGFloat(j) + 0.5) / 8)
                total += 1
                if wins.contains(where: { $0.rect.contains(p) }) { covered += 1 }
            }
        }
        return Double(covered) / Double(total) >= 0.97
    }

    /// Después de Reyes: deshielo una vez y a dormir hasta el 1 de diciembre.
    private func checkSeason() {
        if inSeason() {
            if Prefs.offSeasonOverride { Prefs.offSeasonOverride = false }
            applyVisibility()
            refresh()
            return
        }
        let year = Calendar.current.component(.year, from: copitoToday())
        if !Prefs.offSeasonOverride && Prefs.thawedYear != year {
            Prefs.thawedYear = year
            runThaw()
        } else {
            applyVisibility()
            refresh()
        }
    }

    @objc private func runThaw() {
        guard let rig = mainRig else { return }
        thawing = true
        applyVisibility()
        refresh()
        note.show(L("¡Hasta el 1 de diciembre!", "See you on December 1!"), on: rig)
        // Fin de temporada: si el fondo es de Copito, devolver el que había.
        if Wallpapers.copitoWallpaperActive { Wallpapers.restoreOriginal() }
        piles.meltBoost = 14
        GroundSnow.meltBoost = 14
        // Los muñecos se derriten donde están; los árboles se guardan para el año que viene.
        for (i, item) in yard.items.filter({ $0.kind == .snowman }).enumerated() {
            yard.detach(item)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5 + Double(i) * 0.6) { [weak self] in
                self?.visitors.meltInPlace(item, in: rig, melt: 4) { item.window.orderOut(nil) }
            }
        }
        if balls.count > 0 { balls.count = 0; balls.layout() }
        DispatchQueue.main.asyncAfter(deadline: .now() + 30) { [weak self] in
            guard let self else { return }
            self.thawing = false
            self.piles.meltBoost = 1
            GroundSnow.meltBoost = 1
            self.applyVisibility()
            self.refresh()
        }
    }

    @objc private func toggleOffSeason() {
        Prefs.offSeasonOverride.toggle()
        applyVisibility()
        refresh()
    }

    @objc private func setLanguage(_ sender: NSMenuItem) {
        Prefs.d.set(sender.representedObject as? String ?? "", forKey: "language")
        // El saludo que está en pantalla se reescribe en el idioma nuevo.
        maybeShowDailyNote()
    }

    @objc private func toggleIcicles() { Prefs.icicles.toggle(); tick() }
    @objc private func toggleFrost() { Prefs.frost.toggle(); tick() }
    @objc private func resetPresents() {
        Prefs.d.removeObject(forKey: "presentsOrigin")
        presents.reset()
        maybeShowDailyNote()
    }

    @objc private func toggleAutoPause() {
        Prefs.autoPause.toggle()
        checkPauses()
    }

    @objc private func showWelcome() {
        guard let rig = mainRig else { return }
        welcome.start(on: rig)
    }

    @objc private func openAdvent() {
        guard let n = adventDayNumber() else { return }
        presentAdvent(n)
    }

    private func presentAdvent(_ n: Int) {
        let day = adventDays[n - 1]
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.icon = NSImage(systemSymbolName: "star", accessibilityDescription: nil)
        alert.messageText = L("Día \(n) de Adviento · \(day.title)", "Advent, day \(n) · \(day.title)")
        alert.informativeText = day.isReading ? L("\u{201C}\(day.body)\u{201D}\n\nReina-Valera 1909", "\u{201C}\(day.body)\u{201D}\n\nKing James Version") : day.body
        alert.addButton(withTitle: L("Cerrar", "Close"))
        if day.url != nil { alert.addButton(withTitle: day.isReading ? L("Leer el capítulo", "Read the chapter") : L("Saber más", "Learn more")) }
        if alert.runModal() == .alertSecondButtonReturn, let s = day.url, let url = URL(string: s) {
            NSWorkspace.shared.open(url)
        }
    }

    /// Doble clic en la nieve del suelo (franja de abajo del escritorio, sin ventanas
    /// ni Dock encima): se planta un árbol justo ahí.
    private func plantIfOnSnow(at p: CGPoint) {
        guard let rig = groundSnow(at: p)?.rig, p.y < rig.frame.minY + 70,
              yard.trees < Yard.maxTrees, !windowCovers(p) else { return }
        if let d = dockSnow?.frame, d.insetBy(dx: -6, dy: -6).contains(p) { return }
        // Que no caiga encima de otro árbol o muñeco.
        if yard.items.contains(where: { abs($0.window.frame.midX - p.x) < 40 && $0.attachedTo == nil }) { return }
        yard.add(.tree, atX: p.x, animated: true)
    }

    /// ¿Hay alguna ventana de otra app (de cualquier tipo: Dock, menús, apps) en ese punto?
    private func windowCovers(_ p: CGPoint) -> Bool {
        guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]],
              let primary = NSScreen.screens.first else { return false }
        let me = Int(ProcessInfo.processInfo.processIdentifier)
        for w in list {
            guard (w[kCGWindowOwnerPID as String] as? Int) != me,
                  ((w[kCGWindowAlpha as String] as? Double) ?? 1) > 0.05,
                  let bd = w[kCGWindowBounds as String] as? NSDictionary,
                  let cg = CGRect(dictionaryRepresentation: bd as CFDictionary) else { continue }
            let r = CGRect(x: cg.minX, y: primary.frame.height - cg.maxY, width: cg.width, height: cg.height)
            if r.contains(p) && r.width < primary.frame.width * 0.98 { return true }
            if r.contains(p) && (w[kCGWindowLayer as String] as? Int ?? 0) <= 0 { return true }
        }
        return false
    }

    @objc private func plantTree() {
        guard yard.trees < Yard.maxTrees else { return }
        yard.add(.tree, animated: true)
    }
    @objc private func clearYard() { yard.removeAll() }

    /// Pide el permiso de Accesibilidad, que solo se usa para medir dónde está el Dock.
    @objc private func askAccessibility() {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = L("Nieve al milímetro sobre el Dock", "Snow that fits the Dock exactly")
        alert.informativeText = L("Sin permisos, Copito calcula el tamaño del Dock por sus iconos y puede quedar un poco desajustado. Con el permiso de Accesibilidad lo mide exacto y sabe cuándo se esconde. Copito solo lo usa para eso: no lee nada de lo que escribes ni de tus apps.", "Without permission, Copito estimates the Dock's size from its icons, so the snow can be slightly off. With Accessibility permission it measures the Dock exactly and knows when it hides. Copito uses it only for that: it never reads what you type or anything in your apps.")
        alert.addButton(withTitle: L("Dar permiso", "Allow"))
        alert.addButton(withTitle: L("Ahora no", "Not now"))
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        _ = AXIsProcessTrustedWithOptions([key: true] as CFDictionary)
    }

    @objc private func chooseWallpaper(_ sender: NSMenuItem) {
        guard let url = sender.representedObject as? URL else { return }
        Wallpapers.apply(url)
    }
    @objc private func restoreWallpaper() { Wallpapers.restoreOriginal() }
    @objc private func openWallpaperFolder() { Wallpapers.openFolder() }

    // MARK: Sorpresas

    /// Clic en el saludo de nieve. El Día de los Inocentes, la nieve cae al revés.
    private func greetingClicked() {
        Sounds.shared.play("chime", volume: 0.45)
        if shownGreeting == L("¡Inocente!", "Gotcha!") { runSpecial(.upsideDown); return }
        let egg = easterEggs[Prefs.eggIndex % easterEggs.count]
        Prefs.eggIndex += 1
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { self.present(egg) }
    }

    private func present(_ egg: EasterEgg) {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.icon = NSImage(systemSymbolName: "snowflake", accessibilityDescription: nil)
        switch egg {
        case .reading(let ref, let text):
            alert.messageText = ref
            alert.informativeText = L("\u{201C}\(text)\u{201D}\n\nReina-Valera 1909", "\u{201C}\(text)\u{201D}\n\nKing James Version")
            alert.addButton(withTitle: L("Cerrar", "Close"))
            alert.addButton(withTitle: L("Leer Lucas 2 entero", "Read all of Luke 2"))
            if alert.runModal() == .alertSecondButtonReturn, let url = URL(string: lucas2URL) {
                NSWorkspace.shared.open(url)
            }
        case .link(let title, let teaser, let urlString):
            alert.messageText = title
            alert.informativeText = teaser
            alert.addButton(withTitle: L("Abrir", "Open"))
            alert.addButton(withTitle: L("Ahora no", "Not now"))
            if alert.runModal() == .alertFirstButtonReturn, let url = URL(string: urlString) {
                NSWorkspace.shared.open(url)
            }
        }
    }

    /// Modo secreto durante 20 segundos.
    private func runSpecial(_ mode: SnowMode) {
        specialWork?.cancel()
        setMode(mode)
        let work = DispatchWorkItem { [weak self] in self?.setMode(.normal) }
        specialWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 20, execute: work)
    }

    private func setMode(_ mode: SnowMode) {
        for r in rigs {
            r.field.mode = mode
            r.field.reconfigure()
        }
        if mode != .normal && !snowOn && !hideAll {
            // Aunque la nieve esté parada, el secreto se ve.
            rigs.forEach { $0.show(); $0.field.setRate(Prefs.intensity.factor) }
        } else {
            applyVisibility()
            refresh()
        }
    }

    @objc private func secretGiant() { runSpecial(.giant) }
    @objc private func secretUpsideDown() { runSpecial(.upsideDown) }
    @objc private func secretStars() {
        Sounds.shared.play("chime", volume: 0.45)
        if let rig = mainRig { visitors.meteorShower(on: rig, piles: piles) }
    }

    // MARK: Sistema

    private func observeSystem() {
        let nc = NotificationCenter.default
        nc.addObserver(self, selector: #selector(screensChanged),
                       name: NSApplication.didChangeScreenParametersNotification, object: nil)
        nc.addObserver(self, selector: #selector(stateChanged), name: .NSProcessInfoPowerStateDidChange, object: nil)
        nc.addObserver(self, selector: #selector(stateChanged), name: powerChangedNotification, object: nil)

        let ws = NSWorkspace.shared.notificationCenter
        ws.addObserver(self, selector: #selector(activeSpaceChanged), name: NSWorkspace.activeSpaceDidChangeNotification, object: nil)
        ws.addObserver(self, selector: #selector(spaceChanged), name: NSWorkspace.didActivateApplicationNotification, object: nil)
        ws.addObserver(self, selector: #selector(screensSlept), name: NSWorkspace.screensDidSleepNotification, object: nil)
        ws.addObserver(self, selector: #selector(screensWoke), name: NSWorkspace.screensDidWakeNotification, object: nil)
        ws.addObserver(self, selector: #selector(screensSlept), name: NSWorkspace.sessionDidResignActiveNotification, object: nil)
        ws.addObserver(self, selector: #selector(screensWoke), name: NSWorkspace.sessionDidBecomeActiveNotification, object: nil)

        if let src = IOPSNotificationCreateRunLoopSource(powerSourceCallback, nil)?.takeRetainedValue() {
            CFRunLoopAddSource(CFRunLoopGetMain(), src, .defaultMode)
            powerSource = src
        }
    }

    @objc private func screensChanged() { rebuildRigs() }
    @objc private func screensSlept() { screensAsleep = true; refresh() }
    @objc private func screensWoke() {
        screensAsleep = false
        refresh()
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { self.maybeShowDailyNote() }
    }

    // MARK: Menú

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        let img = NSImage(systemSymbolName: "snowflake", accessibilityDescription: "Copito")
        img?.isTemplate = true
        statusItem.button?.image = img
        dlog("statusItem button=\(statusItem.button != nil) image=\(img != nil)")
        fullMenu.delegate = self
        // Clic: el panel visual. Clic derecho (o Control-clic): el menú completo de siempre.
        statusItem.button?.target = self
        statusItem.button?.action = #selector(statusClicked)
        statusItem.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
        popover.behavior = .transient
        popover.animates = true
        // El tamaño del panel lo marca su contenido; si no, macOS lo recorta por arriba.
        let host = NSHostingController(rootView: SettingsPanel(model: panelModel))
        host.sizingOptions = [.preferredContentSize]
        popover.contentViewController = host
        panelModel.close = { [weak self] in self?.popover.performClose(nil) }
    }

    @objc private func statusClicked() {
        let ev = NSApp.currentEvent
        if ev?.type == .rightMouseUp || ev?.modifierFlags.contains(.control) == true {
            popover.performClose(nil)
            statusItem.menu = fullMenu
            statusItem.button?.performClick(nil)
            statusItem.menu = nil
            return
        }
        if popover.isShown { popover.performClose(nil); return }
        guard let button = statusItem.button else { return }
        panelModel.reload()
        if let v = popover.contentViewController?.view {
            v.layoutSubtreeIfNeeded()
            popover.contentSize = v.fittingSize
        }
        NSApp.activate(ignoringOtherApps: true)
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
    }

    /// Llama a una acción de menú existente desde el panel (mismo código, sin duplicar).
    private func send(_ sel: Selector, tag: Int = 0, object: Any? = nil) {
        let it = NSMenuItem()
        it.tag = tag
        it.representedObject = object
        _ = perform(sel, with: it)
    }

    /// Qué enseña el panel ahora mismo. Para otra estación, otro tema y otros mosaicos.
    private func buildPanel() -> PanelContent {
        let status: String
        if seasonAsleep { status = L("duerme hasta el 1 de diciembre", "asleep until December 1") }
        else if workPaused { status = L("en pausa por una llamada", "paused for a call") }
        else if powerPaused { status = L("en pausa: batería baja", "paused: low battery") }
        else if groundFullscreen { status = L("en pausa: pantalla completa", "paused: full screen") }
        else if coverPaused { status = L("en pausa: escritorio tapado", "paused: desktop covered") }
        else { status = Prefs.enabled ? L("nevando", "snowing") : L("sin nieve", "no snow") }

        var c = PanelContent(theme: .christmas, status: status,
                             mainOn: Prefs.enabled && !seasonAsleep,
                             mainToggle: { [unowned self] in
                                 if self.seasonAsleep { self.toggleOffSeason() } else { self.toggleSnow() }
                             })
        c.choices = [
            PanelChoice(title: L("Intensidad", "Intensity"),
                        options: Intensity.allCases.map { (tag: $0.rawValue, title: $0.title) },
                        selected: Prefs.intensity.rawValue,
                        set: { [unowned self] v in self.send(#selector(self.setIntensity(_:)), tag: v) }),
            PanelChoice(title: L("Viento", "Wind"),
                        options: [(-1, "←"), (0, L("Sin viento", "None")), (1, "→")],
                        selected: Prefs.wind.rawValue,
                        set: { [unowned self] v in self.send(#selector(self.setWind(_:)), tag: v) }),
            PanelChoice(title: L("Dónde cae", "Falls"),
                        options: [(0, L("Detrás", "Behind")), (1, L("Por todo", "Everywhere"))],
                        selected: Prefs.placement.rawValue,
                        set: { [unowned self] v in self.send(#selector(self.setPlacement(_:)), tag: v) }),
        ]
        c.tiles = [
            PanelTile(symbol: "macwindow", title: L("Cuaja", "Settles"), on: Prefs.accumulate,
                      toggle: { [unowned self] in self.toggleAccumulate() }),
            PanelTile(symbol: "drop", title: L("Carámbanos", "Icicles"), on: Prefs.icicles,
                      toggle: { [unowned self] in self.toggleIcicles() }),
            PanelTile(symbol: "aqi.medium", title: L("Escarcha", "Frost"), on: Prefs.frost,
                      toggle: { [unowned self] in self.toggleFrost() }),
            PanelTile(symbol: "speaker.wave.2", title: L("Sonidos", "Sounds"), on: Prefs.sounds,
                      toggle: { [unowned self] in self.toggleSounds() }),
            PanelTile(symbol: "gift", title: L("Visitas", "Visitors"), on: Prefs.visitors,
                      toggle: { [unowned self] in self.toggleVisitors() }),
            PanelTile(symbol: "pawprint", title: L("Trastadas", "Mischief"), on: Prefs.mischief,
                      toggle: { [unowned self] in self.toggleMischief() }),
            PanelTile(symbol: "video.slash", title: L("Pausa en llamadas", "Call pause"), on: Prefs.autoPause,
                      toggle: { [unowned self] in self.toggleAutoPause() }),
            PanelTile(symbol: "battery.50", title: L("Ahorro", "Battery"), on: Prefs.batterySaver,
                      toggle: { [unowned self] in self.toggleBatterySaver() }),
        ]
        var acts: [PanelAction] = [
            PanelAction(symbol: "tree", title: L("Plantar árbol", "Plant a tree"), enabled: yard.trees < Yard.maxTrees,
                        run: { [unowned self] in self.plantTree() }),
            PanelAction(symbol: "figure.stand", title: L("Muñeco (\(min(balls.count, 3))/3)", "Snowman (\(min(balls.count, 3))/3)"),
                        enabled: balls.count >= 3, run: { [unowned self] in self.makeSnowman() }),
            PanelAction(symbol: "wind", title: L("Sacudir la nieve", "Shake off snow"), enabled: Prefs.accumulate,
                        run: { [unowned self] in self.shake() }),
            PanelAction(symbol: "trash", title: L("Recoger el jardín", "Clear the yard"), enabled: !yard.items.isEmpty,
                        run: { [unowned self] in self.clearYard() }),
        ]
        if let n = adventDayNumber() {
            acts.append(PanelAction(symbol: "gift", title: L("Adviento: día \(n)", "Advent: day \(n)"), closesPanel: true,
                                    run: { [unowned self] in self.openAdvent() }))
        }
        if mischiefActive {
            acts.append(PanelAction(symbol: "play.circle", title: L("Ver la trastada", "Replay mischief"), closesPanel: true,
                                    run: { [unowned self] in self.replayMischief() }))
            acts.append(PanelAction(symbol: "arrow.uturn.backward", title: L("Deshacer trastada", "Undo mischief"),
                                    run: { [unowned self] in self.undoMischief() }))
        }
        c.actions = acts

        // Pie: fondo, tamaño, idioma y más.
        var walls: [PanelMenuItem] = Wallpapers.all().map { url in
            PanelMenuItem(title: Wallpapers.title(url), checked: Prefs.wallpaper == url.path,
                          run: { [unowned self] in self.send(#selector(self.chooseWallpaper(_:)), object: url) })
        }
        if !Prefs.originalWallpaper.isEmpty {
            walls.append(PanelMenuItem(title: L("Volver al fondo original", "Restore original"),
                                       run: { [unowned self] in self.restoreWallpaper() }))
        }
        walls.append(PanelMenuItem(title: L("Abrir carpeta de fondos…", "Open wallpapers folder…"), closesPanel: true,
                                   run: { [unowned self] in self.openWallpaperFolder() }))
        let sizes = [(L("Pequeño", "Small"), 70), ("Normal", 100), (L("Grande", "Large"), 135), (L("Muy grande", "Extra large"), 170)]
            .map { t, pct in PanelMenuItem(title: t, checked: Prefs.artScalePercent == pct,
                                           run: { [unowned self] in self.send(#selector(self.setArtScale(_:)), tag: pct) }) }
        let current = Prefs.d.string(forKey: "language") ?? ""
        let langs = [("", L("Automático", "Automatic")), ("es", "Español"), ("en", "English")]
            .map { code, t in PanelMenuItem(title: t, checked: current == code,
                                            run: { [unowned self] in self.send(#selector(self.setLanguage(_:)), object: code) }) }
        var more: [PanelMenuItem] = [
            PanelMenuItem(title: L("Saludo personalizado…", "Custom greeting…"), closesPanel: true,
                          run: { [unowned self] in self.editMessage() }),
            PanelMenuItem(title: L("Abrir al iniciar sesión", "Open at login"),
                          checked: SMAppService.mainApp.status == .enabled,
                          run: { [unowned self] in self.toggleLogin() }),
            PanelMenuItem(title: L("Ver la bienvenida", "Show welcome tour"), closesPanel: true,
                          run: { [unowned self] in self.showWelcome() }),
        ]
        if !AdventPresents.allDays().isEmpty || Prefs.d.array(forKey: "presentsOrigin") != nil {
            more.append(PanelMenuItem(title: L("Devolver los regalos a su sitio", "Put presents back"),
                                      run: { [unowned self] in self.resetPresents() }))
        }
        if DockLocator.atBottom && !AXIsProcessTrusted() {
            more.append(PanelMenuItem(title: L("Ajustar la nieve al Dock…", "Fit snow to the Dock…"), closesPanel: true,
                                      run: { [unowned self] in self.askAccessibility() }))
        }
        if seasonAsleep || Prefs.offSeasonOverride {
            more.append(PanelMenuItem(title: L("Nevar fuera de temporada", "Snow out of season"),
                                      checked: Prefs.offSeasonOverride,
                                      run: { [unowned self] in self.toggleOffSeason() }))
        }
        c.menus = [
            PanelMenu(symbol: "photo", title: L("Fondo", "Wallpaper"), items: walls),
            PanelMenu(symbol: "textformat.size", title: L("Tamaño", "Size"), items: sizes),
            PanelMenu(symbol: "globe", title: L("Idioma", "Language"), items: langs),
            PanelMenu(symbol: "ellipsis.circle", title: L("Más", "More"), items: more),
        ]
        // Con Opción pulsada al abrir, los secretos.
        if NSEvent.modifierFlags.contains(.option) {
            c.menus.append(PanelMenu(symbol: "sparkles", title: L("Secretos", "Secrets"), items: [
                PanelMenuItem(title: L("Copos gigantes", "Giant flakes"), run: { [unowned self] in self.secretGiant() }),
                PanelMenuItem(title: L("Nieve al revés", "Upside-down snow"), run: { [unowned self] in self.secretUpsideDown() }),
                PanelMenuItem(title: L("Lluvia de estrellas", "Shooting stars"), run: { [unowned self] in self.secretStars() }),
                PanelMenuItem(title: L("Que pase Papá Noel", "Send Santa"), run: { [unowned self] in self.visitSanta() }),
                PanelMenuItem(title: L("Que pasen los Reyes", "Send the Three Kings"), run: { [unowned self] in self.visitKings() }),
                PanelMenuItem(title: L("Que salga un elfo", "Send an elf"), run: { [unowned self] in self.visitElf() }),
                PanelMenuItem(title: L("Que pase la quitanieves", "Send the snowplow"), run: { [unowned self] in self.runPlow() }),
                PanelMenuItem(title: L("Trastada de Copito", "Copito mischief"), run: { [unowned self] in self.forceMischief() }),
            ]))
            let sim = Prefs.d.string(forKey: "simulatedDay") ?? ""
            c.menus.append(PanelMenu(symbol: "calendar", title: L("Día", "Day"), items:
                [("", L("Hoy de verdad", "Real today")), ("12-24", L("24 de diciembre", "December 24")),
                 ("12-25", L("25 de diciembre", "December 25")), ("01-06", L("6 de enero", "January 6")),
                 ("01-07", L("7 de enero (deshielo)", "January 7 (thaw)"))].map { code, t in
                    PanelMenuItem(title: t, checked: sim == code, run: { [unowned self] in self.simulateDay(code) })
                }))
        }
        return c
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()

        if seasonAsleep {
            menu.addItem(header(L("Copito duerme hasta el 1 de diciembre", "Copito is asleep until December 1")))
            menu.addItem(item(L("Que nieve igualmente", "Let It Snow Anyway"), #selector(toggleOffSeason)))
            menu.addItem(.separator())
        } else if workPaused {
            menu.addItem(header(L("En pausa: videollamada o presentación", "Paused: video call or presentation")))
        } else if powerPaused {
            menu.addItem(header(L("En pausa: batería baja", "Paused: low battery")))
        } else if coverPaused {
            menu.addItem(header(L("En pausa: ventanas tapando el escritorio", "Paused: windows cover the desktop")))
        }
        menu.addItem(item(Prefs.enabled ? L("Parar la nieve", "Stop Snow") : L("Que nieve", "Let It Snow"), #selector(toggleSnow)))
        if let n = adventDayNumber() {
            menu.addItem(item(L("Adviento: día \(n)", "Advent: Day \(n)"), #selector(openAdvent)))
        }
        menu.addItem(.separator())

        menu.addItem(header(L("Intensidad", "Intensity")))
        for i in Intensity.allCases {
            let it = item(i.title, #selector(setIntensity(_:)), tag: i.rawValue)
            it.state = Prefs.intensity == i ? .on : .off
            menu.addItem(it)
        }
        menu.addItem(.separator())

        menu.addItem(header(L("Dónde cae", "Where It Falls")))
        for p in Placement.allCases {
            let it = item(p.title, #selector(setPlacement(_:)), tag: p.rawValue)
            it.state = Prefs.placement == p ? .on : .off
            menu.addItem(it)
        }
        menu.addItem(.separator())

        menu.addItem(header(L("Viento", "Wind")))
        for wd in Wind.allCases {
            let it = item(wd.title, #selector(setWind(_:)), tag: wd.rawValue)
            it.state = Prefs.wind == wd ? .on : .off
            menu.addItem(it)
        }
        menu.addItem(.separator())

        let acc = item(L("Cuajar sobre las ventanas", "Settle on Windows"), #selector(toggleAccumulate))
        acc.state = Prefs.accumulate ? .on : .off
        menu.addItem(acc)
        if Prefs.accumulate {
            menu.addItem(item(L("Sacudir la nieve", "Shake Off the Snow"), #selector(shake)))
        }
        menu.addItem(.separator())

        if greeting() != nil {
            menu.addItem(item(L("Ver el saludo de hoy", "Show Today's Greeting"), #selector(replayNote)))
        }
        menu.addItem(item(L("Saludo personalizado…", "Custom Greeting…"), #selector(editMessage)))
        let wallItem = NSMenuItem(title: L("Fondo de pantalla", "Wallpaper"), action: nil, keyEquivalent: "")
        let wallMenu = NSMenu()
        let walls = Wallpapers.all()
        if walls.isEmpty {
            let none = NSMenuItem(title: L("Aún no hay fondos", "No wallpapers yet"), action: nil, keyEquivalent: "")
            none.isEnabled = false
            wallMenu.addItem(none)
        }
        for url in walls {
            let it = item(Wallpapers.title(url), #selector(chooseWallpaper(_:)))
            it.representedObject = url
            it.state = Prefs.wallpaper == url.path ? .on : .off
            wallMenu.addItem(it)
        }
        wallMenu.addItem(.separator())
        if !Prefs.originalWallpaper.isEmpty {
            wallMenu.addItem(item(L("Volver al fondo original", "Restore Original Wallpaper"), #selector(restoreWallpaper)))
        }
        wallMenu.addItem(item(L("Abrir carpeta de fondos…", "Open Wallpapers Folder…"), #selector(openWallpaperFolder)))
        wallItem.submenu = wallMenu
        menu.addItem(wallItem)

        let sizeItem = NSMenuItem(title: L("Tamaño de los dibujos", "Drawing Size"), action: nil, keyEquivalent: "")
        let sizeMenu = NSMenu()
        for (title, pct) in [(L("Pequeño", "Small"), 70), ("Normal", 100), (L("Grande", "Large"), 135), (L("Muy grande", "Extra Large"), 170)] {
            let it = item(title, #selector(setArtScale(_:)), tag: pct)
            it.state = Prefs.artScalePercent == pct ? .on : .off
            sizeMenu.addItem(it)
        }
        sizeMenu.addItem(.separator())
        let smaller = item(L("Más pequeño", "Smaller"), #selector(stepArtScale(_:)), tag: -15, key: "-")
        let bigger = item(L("Más grande", "Larger"), #selector(stepArtScale(_:)), tag: 15, key: "+")
        sizeMenu.addItem(smaller); sizeMenu.addItem(bigger)
        smaller.isEnabled = Prefs.artScalePercent > 50
        bigger.isEnabled = Prefs.artScalePercent < 200
        sizeItem.submenu = sizeMenu
        menu.addItem(sizeItem)

        menu.addItem(header(L("Jardín", "Yard")))
        let snowman = item(balls.count >= 3 ? L("Hacer un muñeco de nieve", "Build a Snowman") : L("Hacer un muñeco (faltan bolas: \(balls.count)/3)", "Build a Snowman (snowballs: \(balls.count)/3)"),
                           #selector(makeSnowman))
        snowman.isEnabled = balls.count >= 3
        menu.addItem(snowman)
        let tree = item(yard.trees < Yard.maxTrees ? L("Plantar un árbol de Navidad", "Plant a Christmas Tree") : L("Ya no caben más árboles", "The yard is full of trees"), #selector(plantTree))
        tree.isEnabled = yard.trees < 3
        menu.addItem(tree)
        if !yard.items.isEmpty {
            menu.addItem(item(L("Recoger muñecos y árboles", "Clear Snowmen and Trees"), #selector(clearYard)))
        }
        menu.addItem(.separator())

        if DockLocator.atBottom && !AXIsProcessTrusted() {
            menu.addItem(item(L("Ajustar la nieve al Dock al milímetro…", "Fit Snow to the Dock Exactly…"), #selector(askAccessibility)))
        }

        let snd = item(L("Sonidos", "Sounds"), #selector(toggleSounds))
        snd.state = Prefs.sounds ? .on : .off
        menu.addItem(snd)

        let vis = item(L("Visitas navideñas", "Christmas Visitors"), #selector(toggleVisitors))
        vis.state = Prefs.visitors ? .on : .off
        menu.addItem(vis)
        menu.addItem(.separator())

        let battery = item(L("Ahorrar batería (menos nieve; pausa por debajo del 20 %)", "Save Battery (less snow; pause below 20%)"), #selector(toggleBatterySaver))
        battery.state = Prefs.batterySaver ? .on : .off
        menu.addItem(battery)
        let auto = item(L("Pausa en videollamadas y presentaciones", "Pause During Calls and Presentations"), #selector(toggleAutoPause))
        auto.state = Prefs.autoPause ? .on : .off
        menu.addItem(auto)
        if Prefs.offSeasonOverride && !inSeason() {
            let off = item(L("Nevar fuera de temporada", "Snow Out of Season"), #selector(toggleOffSeason))
            off.state = .on
            menu.addItem(off)
        }
        let langItem = NSMenuItem(title: L("Idioma", "Language"), action: nil, keyEquivalent: "")
        let langMenu = NSMenu()
        let current = Prefs.d.string(forKey: "language") ?? ""
        for (code, title) in [("", L("Automático (el del Mac)", "Automatic (Mac's language)")), ("es", "Español"), ("en", "English")] {
            let it = item(title, #selector(setLanguage(_:)))
            it.representedObject = code
            it.state = current == code ? .on : .off
            langMenu.addItem(it)
        }
        langItem.submenu = langMenu
        menu.addItem(langItem)
        let mis = item(L("Copito y sus trastadas", "Copito's Nightly Mischief"), #selector(toggleMischief))
        mis.state = Prefs.mischief ? .on : .off
        menu.addItem(mis)
        if mischiefActive {
            menu.addItem(item(L("Ver otra vez la trastada de Copito", "Replay Copito's Mischief"), #selector(replayMischief)))
            menu.addItem(item(L("Deshacer la trastada de Copito", "Undo Copito's Mischief"), #selector(undoMischief)))
        }
        let ice = item(L("Carámbanos", "Icicles"), #selector(toggleIcicles))
        ice.state = Prefs.icicles ? .on : .off
        menu.addItem(ice)
        let fr = item(L("Escarcha en las esquinas", "Frost in the Corners"), #selector(toggleFrost))
        fr.state = Prefs.frost ? .on : .off
        menu.addItem(fr)
        if !AdventPresents.allDays().isEmpty || Prefs.d.array(forKey: "presentsOrigin") != nil {
            menu.addItem(item(L("Devolver los regalos a su sitio", "Put the Presents Back in Place"), #selector(resetPresents)))
        }
        menu.addItem(item(L("Ver la bienvenida", "Show Welcome Tour"), #selector(showWelcome)))

        let login = item(L("Abrir al iniciar sesión", "Open at Login"), #selector(toggleLogin))
        login.state = SMAppService.mainApp.status == .enabled ? .on : .off
        menu.addItem(login)

        // Con la tecla Opción pulsada al abrir el menú aparecen los secretos.
        if NSEvent.modifierFlags.contains(.option) {
            menu.addItem(.separator())
            menu.addItem(header(L("Secretos", "Secrets")))
            menu.addItem(item(L("Copos gigantes", "Giant Flakes"), #selector(secretGiant)))
            menu.addItem(item(L("Nieve al revés", "Upside-Down Snow"), #selector(secretUpsideDown)))
            menu.addItem(item(L("Lluvia de estrellas", "Shooting Stars"), #selector(secretStars)))
            menu.addItem(item(L("Que pase Papá Noel", "Send Santa"), #selector(visitSanta)))
            menu.addItem(item(L("Que pasen los Reyes Magos", "Send the Three Kings"), #selector(visitKings)))
            menu.addItem(item(L("Que salga un elfo", "Send an Elf"), #selector(visitElf)))
            menu.addItem(item(L("Que Copito haga una trastada", "Let Copito Make Mischief"), #selector(forceMischief)))
            menu.addItem(item(L("Que pase la quitanieves", "Send the Snowplow"), #selector(runPlow)))
        }

        menu.addItem(.separator())
        menu.addItem(item(L("Acerca de Copito", "About Copito"), #selector(showAbout)))
        menu.addItem(item(L("Novedades de la versión \(AppVersion.short)", "What's New in \(AppVersion.short)"), #selector(openReleaseNotes)))
        let ver = NSMenuItem(title: L("Versión \(AppVersion.display)", "Version \(AppVersion.display)"), action: nil, keyEquivalent: "")
        ver.isEnabled = false
        menu.addItem(ver)
        menu.addItem(item(L("Salir", "Quit Copito"), #selector(quit), key: "q"))
    }

    @objc private func showAbout() {
        NSApp.activate(ignoringOtherApps: true)
        let credits = NSAttributedString(string: L(
            "Nieve en tu escritorio, con trastadas de Copito.\nBuild \(AppVersion.build)\(AppVersion.commit.isEmpty ? "" : " · \(AppVersion.commit)")",
            "Snow on your desktop, with Copito's mischief.\nBuild \(AppVersion.build)\(AppVersion.commit.isEmpty ? "" : " · \(AppVersion.commit)")"),
            attributes: [.font: NSFont.systemFont(ofSize: 11), .foregroundColor: NSColor.secondaryLabelColor])
        NSApp.orderFrontStandardAboutPanel(options: [.credits: credits])
    }

    @objc private func openReleaseNotes() {
        NSWorkspace.shared.open(AppVersion.releaseNotesURL)
    }

    private func item(_ title: String, _ action: Selector, tag: Int = 0, key: String = "") -> NSMenuItem {
        let it = NSMenuItem(title: title, action: action, keyEquivalent: key)
        it.target = self
        it.tag = tag
        return it
    }

    private func header(_ title: String) -> NSMenuItem {
        let it = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        it.isEnabled = false
        return it
    }

    @objc private func toggleSnow() {
        Prefs.enabled.toggle()
        applyVisibility()
        refresh()
    }

    @objc private func setArtScale(_ sender: NSMenuItem) {
        Prefs.artScalePercent = sender.tag
        yard.rescale()
        refresh()
    }

    @objc private func stepArtScale(_ sender: NSMenuItem) {
        Prefs.artScalePercent = Prefs.artScalePercent + sender.tag
        yard.rescale()
        refresh()
    }

    @objc private func setIntensity(_ sender: NSMenuItem) {
        Prefs.intensity = Intensity(rawValue: sender.tag) ?? .normal
        refresh()
    }

    @objc private func setPlacement(_ sender: NSMenuItem) {
        Prefs.placement = Placement(rawValue: sender.tag) ?? .everywhere
        rigs.forEach { $0.placeField() }
        refresh()
    }

    @objc private func setWind(_ sender: NSMenuItem) {
        Prefs.wind = Wind(rawValue: sender.tag) ?? .none
        rigs.forEach { $0.field.configure(size: $0.frame.size, wind: Prefs.wind) }
        refresh()
    }

    @objc private func toggleAccumulate() {
        Prefs.accumulate.toggle()
        if !Prefs.accumulate { piles.shakeAll() }
        refresh()
    }

    @objc private func shake() { piles.shakeAll() }

    @objc private func editMessage() {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = L("Saludo personalizado", "Custom greeting")
        alert.informativeText = L("Sustituye al saludo de cada día (Feliz Navidad, Felices Reyes…). Se escribe con nieve en el escritorio y, si haces clic en él, esconde una sorpresa. Déjalo vacío para volver a los saludos de cada fecha.", "Replaces the daily greeting (Merry Christmas, Happy New Year…). It is written in snow on your desktop and hides a surprise if you click it. Leave it empty to go back to the greetings for each date.")
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 300, height: 24))
        field.stringValue = Prefs.message
        field.placeholderString = seasonalGreeting() ?? L("Feliz Navidad", "Merry Christmas")
        alert.accessoryView = field
        alert.addButton(withTitle: L("Guardar", "Save"))
        alert.addButton(withTitle: L("Cancelar", "Cancel"))
        alert.window.initialFirstResponder = field
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        Prefs.message = field.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        replayNote()
    }

    @objc private func replayNote() {
        guard let rig = mainRig else { return }
        if let text = greeting() { showGreeting(text, on: rig) } else { note.hideNow() }
    }

    @objc private func toggleBatterySaver() {
        Prefs.batterySaver.toggle()
        checkPauses()
        refresh()
    }

    @objc private func toggleLogin() {
        let s = SMAppService.mainApp
        do {
            if s.status == .enabled { try s.unregister() } else { try s.register() }
        } catch {
            NSSound.beep()
        }
    }

    @objc private func quit() { NSApp.terminate(nil) }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()
