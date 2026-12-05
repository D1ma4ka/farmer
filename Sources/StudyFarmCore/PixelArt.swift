public struct PixelArt {
    public let width: Int
    public let height: Int
    public private(set) var rgba: [UInt8]

    private init(_ width: Int, _ height: Int) {
        self.width = width
        self.height = height
        rgba = [UInt8](repeating: 0, count: width * height * 4)
    }

    private mutating func rect(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ color: UInt32) {
        let left = max(0, x), right = min(width, x + w)
        let top = max(0, y), bottom = min(height, y + h)
        guard left < right, top < bottom else { return }
        let red = UInt8(truncatingIfNeeded: color >> 16)
        let green = UInt8(truncatingIfNeeded: color >> 8)
        let blue = UInt8(truncatingIfNeeded: color)
        for row in top..<bottom {
            for column in left..<right {
                let index = (row * width + column) * 4
                rgba[index] = red
                rgba[index + 1] = green
                rgba[index + 2] = blue
                rgba[index + 3] = 255
            }
        }
    }

    private mutating func dot(_ x: Int, _ y: Int, _ color: UInt32) {
        rect(x, y, 1, 1, color)
    }

    private mutating func oval(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ color: UInt32) {
        for row in 0..<h {
            for col in 0..<w {
                let relativeX = Double(2 * col + 1 - w) / Double(w)
                let relativeY = Double(2 * row + 1 - h) / Double(h)
                if relativeX * relativeX + relativeY * relativeY <= 1 {
                    dot(x + col, y + row, color)
                }
            }
        }
    }

    public static let worldWidth = 172
    public static let worldHeight = 72

    public static func farm(night: Bool, weather: FarmWeather = .clear) -> PixelArt {
        var art = PixelArt(worldWidth, worldHeight)
        art.rect(0, 0, 172, 37, night ? 0x263249 : 0xe7be87)
        art.rect(0, 15, 172, 22, night ? 0x303f54 : 0xf2d5a5)
        if weather != .clear {
            let storm = weather == .storm
            art.rect(0, 0, 172, 37, night ? 0x343b55 : storm ? 0x69718a : 0x9caab5)
            art.rect(0, 19, 172, 18, night ? 0x474e66 : storm ? 0x82879a : 0xb5c1c6)
            let clouds: UInt32 = night ? 0x596077 : storm ? 0x535973 : 0xd2d8d9
            for (x, y, w) in [(0, 7, 46), (39, 13, 51), (94, 6, 48), (133, 16, 43)] {
                art.rect(x, y, w, 4, clouds)
                art.rect(x + 6, y - 3, w - 16, 4, clouds)
                art.rect(x + 14, y - 5, w - 27, 4, clouds)
            }
        } else if night {
            art.oval(131, 5, 11, 11, 0xf8e2a5)
            art.oval(135, 3, 10, 10, 0x263249)
            for x in stride(from: 4, to: 169, by: 11) where !(125...146).contains(x) {
                art.dot(x, (x * 7) % 17, x % 3 == 0 ? 0xf4dfa3 : 0x72829c)
            }
        } else {
            art.oval(128, 3, 20, 20, 0xefd39a)
            art.oval(132, 7, 12, 12, 0xffe6aa)
            for (x, y, w) in [(6, 8, 28), (62, 16, 23), (148, 13, 17)] {
                art.rect(x, y, w, 2, 0xf8e2bd)
                art.rect(x + 5, y - 2, w - 10, 3, 0xf8e2bd)
                art.rect(x - 3, y + 2, w - 6, 1, 0xf1d3a6)
            }
        }

        for x in 0..<172 {
            let distant = 19 + ridge(x + 7, span: 38) / 3 + ridge(x + 1, span: 23) / 5
            let near = 25 + ridge(x, span: 49) / 3 + ridge(x + 8, span: 13) / 4
            art.rect(x, distant, 1, 41 - distant, night ? 0x414f62 : 0xafa584)
            art.rect(x, near, 1, 42 - near, night ? 0x354e53 : 0x7d9168)
        }
        art.rect(0, 34, 172, 38, night ? 0x36554b : 0x7e9851)
        art.rect(0, 46, 172, 26, night ? 0x405e4e : 0x8ca85d)
        art.rect(0, 67, 172, 5, night ? 0x355449 : 0x7b974d)

        for i in 0..<290 {
            let x = (31 * i + i * i) % 172
            let y = 35 + (i * 13 + i * i) % 37
            let colors: [UInt32] = night ? [0x496955, 0x2d4d45, 0x426354] : [0xa1b871, 0x698544, 0x96af65]
            art.rect(x, y, i % 4 == 0 ? 3 : 2, 1, colors[i % 3])
            if i % 9 == 0 { art.dot(x + 1, y - 1, colors[i % 3]) }
        }

        let path: UInt32 = night ? 0x72725a : 0xc3ac77
        let pathShadow: UInt32 = night ? 0x5b6552 : 0xad9766
        for y in 46..<72 {
            let center = 40 + (y - 46) * 4 / 3 - (y > 63 ? (y - 63) * 3 : 0)
            let width = 8 + (y - 46) / 3
            art.rect(center - width / 2 - 1, y, width + 2, 1, pathShadow)
            art.rect(center - width / 2, y, width, 1, path)
            if y % 3 == 0 { art.dot(center + y % 5 - 2, y, pathShadow) }
        }

        for (x, y, size) in [(9, 44, 13), (67, 39, 12), (150, 45, 14), (163, 53, 16)] {
            art.tree(x, y, size: size, night: night)
        }
        art.cottage(night: night)

        let fence: UInt32 = night ? 0x776a57 : 0xd7b58b
        let fenceShadow: UInt32 = night ? 0x5d513f : 0xa68059
        art.rect(82, 40, 62, 3, fenceShadow)
        art.rect(82, 40, 62, 1, fence)
        for x in stride(from: 83, through: 143, by: 10) {
            art.rect(x, 38, 2, 8, fenceShadow)
            art.rect(x, 38, 1, 7, fence)
        }

        art.oval(79, 49, 67, 19, night ? 0x2e473e : 0x70834a)
        art.rect(83, 49, 59, 15, night ? 0x503d3c : 0x80563c)
        art.rect(86, 47, 53, 2, night ? 0x6a4e42 : 0xa7744d)
        art.rect(85, 50, 55, 12, night ? 0x6d4e41 : 0x9b6b46)
        for y in stride(from: 51, through: 61, by: 4) {
            art.rect(87, y, 51, 2, night ? 0x544143 : 0x805137)
            for x in stride(from: 89 + y % 5, to: 138, by: 8) {
                art.rect(x, y + 2, 3, 1, night ? 0x89604a : 0xb48054)
            }
        }
        for (x, y) in [(4, 63), (15, 57), (24, 66), (70, 53), (148, 65), (157, 59), (166, 68), (79, 69)] {
            art.rect(x, y, 1, 2, night ? 0x476853 : 0x517942)
            art.dot(x, y - 1, night ? 0xc2a482 : 0xf6d99a)
            art.dot(x + 1, y, night ? 0x9e8589 : 0xd99b7f)
        }
        if weather == .snow {
            let snow: UInt32 = night ? 0xa2b4c6 : 0xe9f1f0
            let shade: UInt32 = night ? 0x788da6 : 0xc3d2db
            for (x, y, size) in [(1, 53, 18), (18, 54, 15), (3, 64, 21), (58, 60, 16),
                                 (70, 67, 25), (97, 68, 34), (149, 56, 20), (147, 66, 25), (29, 49, 5)] {
                art.oval(x, y + 1, size, 4, shade)
                art.oval(x + 1, y, size - 2, 4, snow)
            }
            art.rect(37, 18, 5, 1, snow)
            art.rect(35, 20, 7, 1, snow)
            art.rect(22, 32, 34, 1, snow)
        } else if weather == .fog {
            for (x, y, width) in [(2, 32, 46), (51, 36, 44), (104, 35, 51), (137, 40, 35)] {
                art.rect(x, y, width, 1, night ? 0x8795a1 : 0xd0d5cb)
                art.rect(x + 4, y + 1, width - 8, 1, night ? 0x768894 : 0xbecac0)
            }
        } else if weather == .rain || weather == .storm {
            let puddle: UInt32 = night ? 0x596c86 : 0x91a9b1
            for (x, y, width) in [(3, 61, 16), (39, 60, 14), (68, 68, 12), (148, 57, 14)] {
                art.oval(x, y, width, 3, puddle)
            }
        }
        return art
    }

    public static let precipitationFrames = 12

    public static func precipitation(_ weather: FarmWeather, frame: Int) -> PixelArt {
        var art = PixelArt(worldWidth, worldHeight)
        guard weather.hasPrecipitation else { return art }
        let snow = weather == .snow
        let frame = (frame % precipitationFrames + precipitationFrames) % precipitationFrames
        for index in 0..<(snow ? 42 : weather == .storm ? 64 : 48) {
            let drift = snow ? (frame < 6 ? frame : 12 - frame) : -frame * 2
            let x = (index * 59 + index * index * 3 + drift + worldWidth) % worldWidth
            let y = (index * 7 + index * index + frame * (snow ? 6 : 12)) % worldHeight
            if snow {
                art.rect(x, y, index % 5 == 0 ? 2 : 1, 1, index.isMultiple(of: 3) ? 0xffffff : 0xcadbe0)
            } else {
                art.rect(x, y, 1, 2, 0x9cbccf)
                art.rect(x + 1, y - 2, 1, 2, 0x739bb9)
            }
        }
        return art
    }

    private static func ridge(_ x: Int, span: Int) -> Int {
        let offset = x % span
        return min(offset, span - offset)
    }

    private mutating func tree(_ x: Int, _ y: Int, size: Int, night: Bool) {
        oval(x - size / 2 - 2, y - 2, size + 5, 5, night ? 0x2c4a43 : 0x668247)
        rect(x - 2, y - 11, 4, 11, night ? 0x514539 : 0x795940)
        rect(x - 2, y - 10, 1, 9, night ? 0x776048 : 0xa27b51)
        oval(x - size / 2 - 1, y - size - 4, size + 2, size, night ? 0x273f3e : 0x425e38)
        oval(x - size / 2, y - size - 5, size - 1, size - 1, night ? 0x355950 : 0x5e8244)
        oval(x - size / 2 + 1, y - size - 5, size - 4, size - 4, night ? 0x467064 : 0x78984f)
        rect(x - 3, y - size + 1, 3, 1, night ? 0x5b7f69 : 0x93aa5e)
        dot(x + 2, y - size + 3, night ? 0xa78a67 : 0xdbab63)
    }

    private mutating func cottage(night: Bool) {
        let wall: UInt32 = night ? 0x957457 : 0xe4b77c
        let trim: UInt32 = night ? 0x654b3f : 0xa3704b
        let roof: UInt32 = night ? 0x794e53 : 0x9f4d45
        let tile: UInt32 = night ? 0x986668 : 0xc46b56
        let roofEdge: UInt32 = night ? 0x483a45 : 0x6a3b3e
        oval(18, 46, 47, 8, night ? 0x2c4a42 : 0x67854c)
        rect(22, 32, 34, 18, wall)
        for y in stride(from: 35, to: 49, by: 4) { rect(22, y, 34, 1, trim) }
        rect(22, 33, 2, 17, trim)
        rect(54, 33, 2, 17, trim)
        rect(47, 18, 5, 11, trim)
        rect(46, 17, 7, 2, roofEdge)
        for dy in 0..<16 {
            let edge = dy * 6 / 5
            let y = 18 + dy
            rect(38 - edge, y, edge * 2 + 3, 1, dy > 13 ? roofEdge : roof)
            if dy % 3 == 1 {
                rect(38 - edge, y, edge * 2 + 2, 1, tile)
                for x in stride(from: 42 - edge, to: 39 + edge, by: 6) { dot(x, y, roof) }
            }
        }
        rect(35, 38, 9, 12, trim)
        rect(36, 39, 7, 11, night ? 0x59494d : 0x835840)
        rect(37, 40, 2, 9, trim)
        dot(41, 45, 0xf4be72)
        rect(34, 50, 11, 2, trim)
        for x in [25, 47] {
            rect(x, 37, 6, 7, trim)
            rect(x + 1, 38, 4, 5, night ? 0xffcf73 : 0x91b3a4)
            rect(x + 2, 38, 1, 5, trim)
            rect(x, 40, 6, 1, trim)
            rect(x - 1, 44, 8, 2, roofEdge)
            dot(x + 1, 43, 0xc98062)
            dot(x + 4, 43, 0xe0a26c)
        }
    }

    public static func plant(_ crop: Crop, stage: Int) -> PixelArt {
        var art = PixelArt(24, 21)
        let step = max(0, min(stage, 5))
        let dark: UInt32 = 0x3c613c
        let tones: [Crop: (UInt32, UInt32, UInt32)] = [
            .radish: (0x648f46, 0x98b956, 0xc48169), .wheat: (0x85924b, 0xa6b359, 0xe9b86d),
            .potato: (0x65774c, 0x97a973, 0xb89165), .tomato: (0x598749, 0x7ba657, 0xd8bc80),
            .carrot: (0x54894b, 0x90b766, 0xae784b), .corn: (0x719554, 0x9caf61, 0xf2cc81),
            .watermelon: (0x5d9162, 0x81b775, 0x92816d), .pumpkin: (0x7c9850, 0xb0ba69, 0xf4d096)
        ]
        let (leaf, bright, seed) = tones[crop] ?? (0x648f46, 0x98b956, 0xd8ae72)
        if step == 0 {
            art.oval(7, 17, 10, 3, 0x684a39)
            art.rect(10, 17, 4, 1, 0xa07351)
            art.dot(11, 16, seed)
            return art
        }
        art.oval(4, 17, 16, 4, 0x654938)
        let top = 17 - step * 2
        if crop != .watermelon && crop != .pumpkin {
            art.rect(11, top, 2, 19 - top, dark)
            art.rect(12, top, 1, 18 - top, leaf)
        }
        switch crop {
        case .radish, .carrot, .potato:
            art.oval(7 - step / 2, top + 1, 6, 3 + step / 2, dark)
            art.oval(13, top - 1, 4 + step / 2, 4, leaf)
            art.rect(13, top, 3, 1, bright)
            if step >= 3 {
                switch crop {
                case .radish:
                    art.oval(8 - step / 3, 13, step + 3, 6, 0xb14d64)
                    art.oval(9, 13, step, 4, 0xe97988)
                    art.rect(11, 18, 2, 2, 0xf2bea0)
                    art.dot(12, 20, 0xf2bea0)
                case .carrot:
                    for row in 0..<8 {
                        let width = max(1, step + 2 - row)
                        art.rect(12 - width / 2, 11 + row, width, 1, 0xdb783c)
                    }
                    art.rect(10, 12, 3, 1, 0xffb351)
                    art.rect(10, 15, 2, 1, 0xa75536)
                    art.rect(11, top - 3, 1, 4, bright)
                default:
                    art.oval(5, 14, step + 4, 6, 0xbd9054)
                    art.oval(12, 13, step + 3, 6, 0xdab471)
                    art.dot(8, 16, 0x8c644b)
                    art.dot(15, 15, 0xf2d28d)
                    if step == 5 {
                        art.dot(10, top - 1, 0xd1a2c2)
                        art.dot(15, top, 0xe2c3d7)
                    }
                }
            }
        case .wheat, .corn:
            let xPositions = crop == .wheat ? [7, 12, 16] : [12]
            for (index, x) in xPositions.enumerated() {
                let tip = top + (index == 1 ? -2 : 0)
                art.rect(x, tip, 1, 19 - tip, dark)
                art.rect(x - 3, tip + 5, 3, 2, leaf)
                art.rect(x + 1, tip + 3, 3, 2, bright)
                if step >= 3 {
                    let gold: UInt32 = step == 5 ? 0xefbd60 : 0xcba65c
                    if crop == .corn {
                        art.oval(x - 3, tip + 1, 6, 9, gold)
                        art.rect(x - 1, tip + 2, 1, 5, 0xf9dc87)
                        art.rect(x - 4, tip + 5, 2, 6, leaf)
                        art.rect(x + 2, tip + 5, 2, 6, dark)
                    } else {
                        for row in stride(from: tip, through: tip + step, by: 2) {
                            art.rect(x - 1, row, 3, 1, gold)
                        }
                        art.dot(x, tip - 1, gold)
                    }
                }
            }
        case .tomato:
            art.rect(15, top - 1, 1, 20 - top, 0xbc8a58)
            art.oval(6, top + 2, 7, 4, leaf)
            art.oval(12, top, 7, 4, bright)
            if step >= 3 {
                let fruit: UInt32 = step == 5 ? 0xe46c54 : 0xa38953
                for (x, y) in [(7, 13), (14, 11), (11, 16)].prefix(step - 2) {
                    art.oval(x, y, 5, 5, fruit)
                    art.rect(x + 1, y, 3, 1, dark)
                    art.dot(x + 1, y + 2, step == 5 ? 0xffa36b : 0xc3ab65)
                }
            }
        case .watermelon, .pumpkin:
            art.rect(5 - step / 2, 16, 12 + step, 2, dark)
            art.oval(4 - step / 2, 13, 6 + step / 2, 4, leaf)
            art.oval(15, 11 + (5 - step), 4 + step / 2, 4, bright)
            if step >= 3 {
                let width = step * 2 + (crop == .pumpkin ? 5 : 6)
                let height = step + (crop == .pumpkin ? 6 : 4)
                let x = 12 - width / 2
                let y = 19 - height
                if crop == .watermelon {
                    art.oval(x, y, width, height, 0x467a48)
                    art.oval(x + 1, y, width - 3, height - 2, 0x69a354)
                    for stripe in stride(from: x + 3, to: x + width - 1, by: 4) {
                        art.rect(stripe, y + 2, 1, height - 4, 0x315e44)
                        art.dot(stripe + 1, y + 2, 0x315e44)
                    }
                } else {
                    art.oval(x, y, width, height, step == 5 ? 0xce843b : 0x9f8949)
                    art.oval(x + 2, y, width - 3, height - 1, step == 5 ? 0xf6b94e : 0xc1aa58)
                    art.oval(x + 5, y + 1, width - 9, height - 2, step == 5 ? 0xffd782 : 0xdcc36e)
                    art.rect(11, y - 2, 2, 3, dark)
                    if step == 5 {
                        art.rect(18, 5, 1, 5, 0xffe6a3)
                        art.rect(16, 7, 5, 1, 0xffe6a3)
                    }
                }
            }
        }
        // At intermediate stages the cotyledons, stem and fruit change independently.
        return art
    }

    public enum FarmWork: Int, CaseIterable {
        case rest, walk, water, till, harvest
    }

    public static func farmer(work: FarmWork, frame: Int, night: Bool) -> PixelArt {
        var art = PixelArt(26, 24)
        let step = frame % 4
        let bob = work == .walk && step % 2 == 1 ? 1 : 0
        let ink: UInt32 = 0x483a43
        let pants: UInt32 = night ? 0x435373 : 0x556b82
        let shirt: UInt32 = night ? 0x8c685e : 0xbd7864
        let skin: UInt32 = night ? 0xc89576 : 0xeab583
        let hat: UInt32 = night ? 0xc09158 : 0xe0ad65
        art.oval(6, 21, 14, 3, night ? 0x32473f : 0x71834d)
        let leftLeg = work == .walk ? [8, 9, 10, 9][step] : 8
        let rightLeg = work == .walk ? [15, 14, 13, 14][step] : 14
        art.rect(leftLeg, 17 - bob, 3, 5, pants)
        art.rect(rightLeg, 17 - bob, 3, 5, pants)
        art.rect(leftLeg - 1, 21 - bob, 4, 2, ink)
        art.rect(rightLeg, 21 - bob, 4, 2, ink)
        art.rect(8, 12 - bob, 9, 6, shirt)
        art.rect(10, 14 - bob, 6, 5, pants)
        art.rect(10, 12 - bob, 1, 4, pants)
        art.rect(15, 12 - bob, 1, 4, pants)
        art.dot(11, 15 - bob, hat)
        art.rect(8, 6 - bob, 9, 6, skin)
        art.rect(8, 7 - bob, 2, 4, ink)
        art.dot(15, 9 - bob, ink)
        art.rect(8, 3 - bob, 9, 4, hat)
        art.rect(10, 2 - bob, 6, 2, night ? 0xdab16d : 0xf6d28a)
        art.rect(6, 6 - bob, 14, 1, hat)
        art.rect(8, 5 - bob, 9, 1, 0x997047)

        switch work {
        case .water:
            let y = step < 2 ? 14 : 16
            art.rect(17, y, 2, 2, skin)
            art.rect(18, y + 1, 5, 4, 0x57898b)
            art.rect(20, y, 2, 1, 0x92b7ae)
            art.rect(22, y + 2, 3, 1, 0x92b7ae)
            if step >= 2 {
                art.dot(24, 20 + step % 2, 0xbde2da)
                art.dot(25, 22, 0xa6c8c0)
            }
        case .till:
            let y = step < 2 ? 12 : 16
            art.rect(17, y, 3, 2, skin)
            for offset in 0..<5 { art.dot(18 + offset, y + offset, 0xa77b59) }
            art.rect(21, y + 5, 5, 1, 0xb2b1a1)
            if step >= 2 { art.dot(25, 21 - step % 2, 0xcd945f) }
        case .harvest:
            let y = [16, 14, 10, 8][step]
            art.rect(17, y, 3, 3, skin)
            art.rect(19, y + 1, 7, 4, 0xaf794a)
            art.rect(19, y, 7, 1, 0xead18c)
            art.rect(21, y - 2, 3, 2, 0x82a156)
        case .rest, .walk:
            let y = work == .walk ? 13 + step % 2 : 14
            art.rect(17, y - bob, 2, 3, shirt)
            art.rect(17, y + 2 - bob, 2, 2, skin)
        }
        return art
    }

    public static func sparkle(gold: Bool) -> PixelArt {
        var art = PixelArt(5, 5)
        art.rect(2, 0, 1, 5, gold ? 0xffce70 : 0xe7d9a1)
        art.rect(0, 2, 5, 1, gold ? 0xffce70 : 0xe7d9a1)
        art.dot(2, 2, 0xfff1c2)
        return art
    }
}
