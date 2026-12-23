// Made-up desktop files for recording a clip of Desktop Jungle.
//
//   swift scripts/clip-files.swift start   turn Stacks off, add the files
//   swift scripts/clip-files.swift reset   put the files back for another take
//   swift scripts/clip-files.swift stop    remove the files, turn Stacks back on
//
// Only ever removes files it made itself, which it recognises by a hidden mark.
// The terminal needs Accessibility permission (for the Stacks menu item) and
// permission to control Finder (to place the icons).
import AppKit

let desktop = FileManager.default.urls(for: .desktopDirectory, in: .userDomainMask)[0]
let mark = "app.desktopjungle.clip"
let stacksNote = "app.desktopjungle.clip.stacks"  // remembers that Stacks was on

struct Fake { let name: String; let days: Double; let text: String }
let fakes = [
    Fake(name: "FINAL_v7.pdf", days: 200, text: "Final Final\nVersion 7"),
    Fake(name: "Learn Guitar", days: 160, text: ""),
    Fake(name: "gym plan.txt", days: 340, text: "GYM PLAN\n\nMonday: legs\nTuesday: rest\nWednesday: rest\nThursday: rest\nFriday: think about gym"),
    Fake(name: "sunset.png", days: 130, text: ""),
    Fake(name: "My Novel.txt", days: 110, text: "MY NOVEL\n\nChapter 1\n\nIt was a dark and stormy night.\n\n(finish later)"),
    Fake(name: "Old Invoices", days: 75, text: ""),
    Fake(name: "ideas.txt", days: 58, text: "IDEAS\n\n- app but for frogs\n- uber for soup\n- nap subscription"),
    Fake(name: "slides.pdf", days: 44, text: "Q3 Slides\nDraft"),
    Fake(name: "Holiday Pics", days: 25, text: ""),
    Fake(name: "shopping.txt", days: 16, text: "SHOPPING\n\nmilk\neggs\na bigger desk"),
    Fake(name: "logo.png", days: 1, text: ""),
    Fake(name: "todo.txt", days: 0, text: "TODO\n\n1. tidy desktop"),
]
// Finder's icon centres, from the top left of the screen.
let columns = 4, origin = CGPoint(x: 820, y: 150), spacing = CGSize(width: 125, height: 130)

func fail(_ s: String) -> Never { print("Stopped: \(s)"); exit(1) }

// MARK: Files

func url(_ f: Fake) -> URL { desktop.appendingPathComponent(f.name) }
func exists(_ u: URL) -> Bool { (try? FileManager.default.attributesOfItem(atPath: u.path)) != nil }
func isOurs(_ u: URL) -> Bool { getxattr(u.path, mark, nil, 0, 0, XATTR_NOFOLLOW) >= 0 }

/// Backdates everything the app looks at, including when the file reached the Desktop.
func age(_ u: URL, _ days: Double) throws {
    let date = Date().addingTimeInterval(-days * 86_400 - 60)
    try FileManager.default.setAttributes([.creationDate: date, .modificationDate: date], ofItemAtPath: u.path)
    var list = attrlist()
    list.bitmapcount = UInt16(ATTR_BIT_MAP_COUNT)
    list.commonattr = attrgroup_t(ATTR_CMN_ADDEDTIME)
    var time = timespec(tv_sec: Int(date.timeIntervalSince1970), tv_nsec: 0)
    guard setattrlist(u.path, &list, &time, MemoryLayout<timespec>.size, 0) == 0 else { fail("couldn't backdate \(u.lastPathComponent)") }
}

func pdf(_ text: String) -> Data {
    let data = NSMutableData(), consumer = CGDataConsumer(data: data)!
    var page = CGRect(x: 0, y: 0, width: 420, height: 560)
    let ctx = CGContext(consumer: consumer, mediaBox: &page, nil)!
    ctx.beginPDFPage(nil)
    NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
    NSColor.white.setFill(); page.fill()
    NSColor.systemIndigo.setFill(); CGRect(x: 0, y: 470, width: 420, height: 90).fill()
    text.draw(at: CGPoint(x: 40, y: 330), withAttributes: [.font: NSFont.boldSystemFont(ofSize: 54), .foregroundColor: NSColor.black])
    ctx.endPDFPage(); ctx.closePDF()
    return data as Data
}

func picture(_ name: String) -> Data {
    let sunset = name.hasPrefix("sunset"), w = sunset ? 600 : 480, h = sunset ? 420 : 480
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: w, pixelsHigh: h, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
                               isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let all = NSRect(x: 0, y: 0, width: w, height: h)
    if sunset {
        NSGradient(colors: [.systemPurple, .systemOrange, .systemYellow])!.draw(in: all, angle: -90)
        NSColor.white.setFill(); NSBezierPath(ovalIn: NSRect(x: 240, y: 90, width: 120, height: 120)).fill()
        NSColor(red: 0.2, green: 0.12, blue: 0.35, alpha: 1).setFill(); NSRect(x: 0, y: 0, width: w, height: 140).fill()
    } else {
        NSColor.systemTeal.setFill(); all.fill()
        NSColor.white.setFill(); NSBezierPath(ovalIn: all.insetBy(dx: 90, dy: 90)).fill()
        NSColor.systemPink.setFill(); NSBezierPath(ovalIn: all.insetBy(dx: 170, dy: 170)).fill()
    }
    return rep.representation(using: .png, properties: [:])!
}

func remove() throws {
    for f in fakes where exists(url(f)) && isOurs(url(f)) { try FileManager.default.removeItem(at: url(f)) }
}

func create() throws {
    for f in fakes {
        let u = url(f)
        switch u.pathExtension {
        case "": try FileManager.default.createDirectory(at: u, withIntermediateDirectories: false)
        case "png": try picture(f.name).write(to: u, options: .withoutOverwriting)
        case "pdf": try pdf(f.text).write(to: u, options: .withoutOverwriting)
        default: try Data(f.text.utf8).write(to: u, options: .withoutOverwriting)
        }
        guard setxattr(u.path, mark, "1", 1, 0, 0) == 0 else { fail("couldn't mark \(f.name)") }
    }
}

// MARK: Finder

func place() {
    let lines = fakes.enumerated().map { i, f in
        "set desktop position of item \"\(f.name)\" of desktop to {\(Int(origin.x) + i % columns * Int(spacing.width)), \(Int(origin.y) + i / columns * Int(spacing.height))}"
    }
    var error: NSDictionary?
    NSAppleScript(source: "tell application \"Finder\"\n" + lines.joined(separator: "\n") + "\nend tell")!.executeAndReturnError(&error)
    if let error { print("Couldn't place the icons: \(error[NSAppleScript.errorMessage] ?? error)") }
}

func get(_ e: AXUIElement, _ a: String) -> AnyObject? {
    var v: AnyObject?
    AXUIElementCopyAttributeValue(e, a as CFString, &v)
    return v
}

func stacksItem() -> AXUIElement {
    guard AXIsProcessTrusted() else { fail("your terminal needs Accessibility permission to switch Stacks") }
    guard let finder = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.finder").first,
          let bar = get(AXUIElementCreateApplication(finder.processIdentifier), "AXMenuBar") else { fail("Finder isn't running") }
    func find(_ e: AXUIElement) -> AXUIElement? {
        if get(e, "AXTitle") as? String == "Use Stacks" { return e }
        for c in get(e, "AXChildren") as? [AXUIElement] ?? [] { if let hit = find(c) { return hit } }
        return nil
    }
    guard let item = find(bar as! AXUIElement) else { fail("couldn't find Use Stacks in Finder's View menu") }
    return item
}

func stacksOn() -> Bool { (get(stacksItem(), "AXMenuItemMarkChar") as? String)?.isEmpty == false }

func setStacks(_ on: Bool) {
    guard stacksOn() != on else { return }
    let item = stacksItem()
    guard get(item, "AXEnabled") as? Bool == true else { fail("click an empty part of the Desktop, then run this again") }
    AXUIElementPerformAction(item, "AXPress" as CFString)
    Thread.sleep(forTimeInterval: 1.5)
    guard stacksOn() == on else { fail("Stacks didn't switch; use Finder's View menu > Use Stacks") }
}

// MARK: Commands

let defaults = UserDefaults(suiteName: "app.desktopjungle.clip")!
func fill() throws {
    try create()
    Thread.sleep(forTimeInterval: 2)
    place()
    Thread.sleep(forTimeInterval: 2)
    for f in fakes { try age(url(f), f.days) }
}

switch CommandLine.arguments.dropFirst().first {
case "start":
    for f in fakes where exists(url(f)) { fail(isOurs(url(f)) ? "already started; use reset or stop" : "you already have a \(f.name)") }
    if stacksOn() { defaults.set(true, forKey: stacksNote); setStacks(false) }
    try fill()
    print("Ready.")
case "reset":
    for f in fakes where exists(url(f)) && !isOurs(url(f)) { fail("\(f.name) isn't one of ours") }
    try remove()
    // Long enough for the app to forget they were opened, and for blooms to end.
    Thread.sleep(forTimeInterval: 7)
    try fill()
    print("Ready for another take.")
case "stop":
    try remove()
    if defaults.bool(forKey: stacksNote) { setStacks(true); defaults.removeObject(forKey: stacksNote) }
    print("Fake files removed, Stacks \(stacksOn() ? "on" : "off"). Any you put in the Trash are still there.")
default:
    print("Use: swift scripts/clip-files.swift start | reset | stop")
}
