import CoreGraphics
import Foundation

/// Draws what a click on the ground plants, and what a shaken tree drops.
enum SproutPainter {
    static let size = CGSize(width: 76, height: 72)

    /// Stands in the middle of the bottom edge.
    static func sprout(_ scene: Scene, seed: UInt32, style: ArtStyle, scale: Double) -> CGImage? {
        PixelArt.draw(width: size.width, height: size.height, origin: 0, style: style, scale: scale) { b in
            var r = SeededRandom(seed)
            let x = size.width / 2, y = size.height - 2, big = r.next(0.8, 1.1), kind = Int(r.next(0, 4))
            let corals: [Shades] = [(.hex(0xFFB3C4), .hex(0xF0759C), .hex(0xB53E6E)), (.hex(0xFFC489), .hex(0xF08A3C), .hex(0xB8501F)), (.hex(0xD9C2FF), .hex(0xA58BE0), .hex(0x6A4FB0))]
            func mushroom(_ dx: Double, _ h: Double, _ s: Double) { PlantPainter.mushroom(b, Plant.Mushroom(x: x + dx, height: h, size: s, lean: 1), 1, style, base: y) }
            switch (scene, kind) {
            case (.jungle, 0): BackdropPainter.fern(b, x, y, 44 * big, 7, style)
            case (.jungle, 1): TropicPainter.bananaPlant(b, x, y, 58 * big, style)
            case (.jungle, _):
                for (dx, h, lean, tone) in [(-4.0, 34.0, -0.7, 2), (5, 36, 0.7, 1), (0, 48, 0, 0)] { TropicPainter.monstera(b, x + dx, y, h * big, lean: lean, style, tone: tone) }
                if kind == 3 { BackdropPainter.blossom(b, x + 9, y - 8, 6, 0, style) }
            case (.forest, 0): mushroom(-3, 22, 11); mushroom(9, 13, 7)
            case (.forest, 1): BackdropPainter.fern(b, x, y, 38 * big, 7, style); mushroom(2, 11, 6)
            case (.forest, _): ForestPainter.pine(b, x, y, 60 * big, style, tone: kind - 2)
            case (.desert, 0): DesertPainter.barrel(b, x, y - 6, 11 * big, style)
            case (.desert, _): DesertPainter.cactus(b, x, y, 52 * big, style, arms: kind == 1 ? 2 : 1, flower: kind != 3)
            case (.snow, 0): b.isolated { b.ctx.translateBy(x: x - 22, y: y - 54); b.ctx.scaleBy(x: 0.7, y: 0.7); SnowPainter.snowman(b, style) }
            case (.snow, _): SeasonPainter.fir(b, x, y, 58 * big, style)
            case (.ocean, 0): OceanPainter.weed(b, x, y, 52 * big, style, seed: seed)
            case (.ocean, 1): OceanPainter.tubes(b, x, y, 34 * big, r.pick(corals), style)
            case (.ocean, _): OceanPainter.branch(b, x, y, 48 * big, r.pick(corals), style, seed: seed)
            case (.spring, _):
                let colors: [Shades] = [(.hex(0xFF9DB8), .hex(0xF0608A), .hex(0xB83A66)), (.hex(0xFFE68A), .hex(0xFFC933), .hex(0xD9902A)), (.hex(0xD9C2FF), .hex(0xA58BE0), .hex(0x6A4FB0))]
                for (i, dx) in [-9.0, 9, 0].enumerated() { SeasonPainter.tulip(b, x + dx, y, (i == 2 ? 38 : 27) * big, colors[(i + kind) % 3], style) }
            case (.summer, 0): SummerPainter.castle(b, x, y, 26 * big, style)
            case (.summer, 1): SummerPainter.parasol(b, x, y, 46 * big, style)
            case (.summer, _): SummerPainter.palm(b, x, y, 60 * big, lean: kind == 2 ? 1 : -1, style)
            case (.autumn, 0): mushroom(-3, 20, 10); mushroom(8, 12, 7)
            case (.autumn, _):
                BackdropPainter.pumpkin(b, x, y, 16 * big, style)
                for d in [-17.0, 15] { BackdropPainter.leaf(b, x + d, y - 2, 11, r.next(-0.4, 0.4), Int(r.next(0, 4)), style) }
            }
        }
    }

    /// What falls out of something that's shaken. 24 points square.
    static func treat(_ scene: Scene, style: ArtStyle, scale: Double) -> CGImage? {
        PixelArt.draw(width: 24, height: 24, origin: 0, style: style, scale: scale) { b in
            switch scene {
            case .jungle: TropicPainter.banana(b, 12, 11, 17, 0.3, style)
            case .forest: ForestPainter.cone(b, 12, 12, 16, 0.3, style)
            case .desert: BackdropPainter.blossom(b, 12, 12, 7, 0, style)
            case .snow: b.solid(CGPath(ellipseIn: CGRect(x: 5, y: 5, width: 14, height: 14), transform: nil), (.hex(0xFFFFFF), .hex(0xFFFFFF), .hex(0xB9D6EE)), style)
            case .ocean: OceanPainter.bubble(b, 12, 12, 8, style)
            case .spring: BackdropPainter.blossom(b, 12, 12, 7, 1, style)
            case .summer: SummerPainter.shell(b, 12, 15, 7, style)
            case .autumn: BackdropPainter.leaf(b, 12, 12, 17, 0.5, 0, style)
            }
        }
    }
}
