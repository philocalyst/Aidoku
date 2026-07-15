//
//  GIFDecoder.swift
//  AidokuImages
//
//  First-frame GIF decode path + multi-frame scaffolding for later animation.
//

import Foundation

/// Animated image container (multi-frame structure; decode path fills frame 0 today).
public struct AnimatedImageData: Sendable, Hashable {
    public struct Frame: Sendable, Hashable {
        public var image: ImageData
        /// Frame delay in centiseconds (GIF native unit). 0 means "use default".
        public var delayCentiseconds: Int

        public init(image: ImageData, delayCentiseconds: Int = 10) {
            self.image = image
            self.delayCentiseconds = delayCentiseconds
        }

        public var delay: TimeInterval {
            let cs = delayCentiseconds <= 1 ? 10 : delayCentiseconds
            return TimeInterval(cs) / 100.0
        }
    }

    public var frames: [Frame]
    public var loopCount: Int // 0 = forever

    public init(frames: [Frame], loopCount: Int = 0) {
        self.frames = frames
        self.loopCount = loopCount
    }

    public var firstFrame: ImageData? {
        frames.first?.image
    }
}

public enum GIFDecoder: Sendable {
    /// Decode only the first image frame (still-image path for covers / placeholders).
    public static func decodeFirstFrame(_ data: Data) throws -> ImageData {
        let animated = try decode(data, maxFrames: 1)
        guard let frame = animated.firstFrame else {
            throw ImageError.decodeFailed("GIF contained no frames")
        }
        return frame
    }

    /// Full multi-frame decode. Currently implements a minimal GIF89a reader with LZW.
    /// Callers that only need a still should prefer `decodeFirstFrame`.
    public static func decode(_ data: Data, maxFrames: Int = Int.max) throws -> AnimatedImageData {
        var reader = GIFReader(data: data)
        try reader.readHeader()
        var frames: [AnimatedImageData.Frame] = []
        var loopCount = 0
        var gct: [RGB] = []
        var logicalWidth = 0
        var logicalHeight = 0
        var backgroundIndex = 0
        var gctAvailable = false

        logicalWidth = reader.logicalScreenWidth
        logicalHeight = reader.logicalScreenHeight
        backgroundIndex = reader.backgroundColorIndex
        gctAvailable = reader.hasGlobalColorTable
        if gctAvailable {
            gct = try reader.readColorTable(count: reader.globalColorTableSize)
        }

        var graphicControl: GraphicControl?
        var canvas = [UInt8](repeating: 0, count: logicalWidth * logicalHeight * 4)
        // Transparent background
        for i in stride(from: 3, to: canvas.count, by: 4) {
            canvas[i] = 0
        }

        while frames.count < maxFrames {
            guard let block = try reader.nextBlock() else { break }
            switch block {
            case .applicationExtension(let app):
                if app.isNETSCAPE2 {
                    loopCount = app.loopCount
                }
            case .graphicControl(let gc):
                graphicControl = gc
            case .imageDescriptor(let desc):
                let lct: [RGB]
                if desc.hasLocalColorTable {
                    lct = try reader.readColorTable(count: desc.localColorTableSize)
                } else {
                    lct = gct
                }
                guard !lct.isEmpty else {
                    throw ImageError.decodeFailed("GIF missing color table")
                }
                let minCodeSize = try reader.readByte()
                let subblocks = try reader.readSubBlocks()
                let indices = try GIFLZW.decompress(
                    minCodeSize: Int(minCodeSize),
                    data: subblocks,
                    expectedCount: desc.width * desc.height
                )
                let frameImage = composeFrame(
                    indices: indices,
                    descriptor: desc,
                    colorTable: lct,
                    graphicControl: graphicControl,
                    canvasWidth: logicalWidth,
                    canvasHeight: logicalHeight,
                    canvas: &canvas
                )
                let delay = graphicControl?.delayCentiseconds ?? 10
                frames.append(.init(image: frameImage, delayCentiseconds: delay))
                graphicControl = nil
            case .trailer:
                return AnimatedImageData(frames: frames, loopCount: loopCount)
            case .comment, .unknownExtension:
                continue
            }
        }

        if frames.isEmpty {
            throw ImageError.decodeFailed("GIF contained no frames")
        }
        return AnimatedImageData(frames: frames, loopCount: loopCount)
    }

    // MARK: - Frame composition

    private static func composeFrame(
        indices: [UInt8],
        descriptor: ImageDescriptor,
        colorTable: [RGB],
        graphicControl: GraphicControl?,
        canvasWidth: Int,
        canvasHeight: Int,
        canvas: inout [UInt8]
    ) -> ImageData {
        let transparentIndex = graphicControl?.transparentColorFlag == true
            ? graphicControl?.transparentColorIndex
            : nil

        // Disposal is simplified: we draw into the canvas and snapshot.
        // Full multi-frame disposal methods are scaffolded for later.
        var local = [UInt8](repeating: 0, count: descriptor.width * descriptor.height * 4)
        let count = min(indices.count, descriptor.width * descriptor.height)
        for i in 0..<count {
            let colorIndex = Int(indices[i])
            let x = i % descriptor.width
            let y = i / descriptor.width
            let px = descriptor.left + x
            let py = descriptor.top + y
            guard px < canvasWidth, py < canvasHeight else { continue }

            if let transparentIndex, colorIndex == transparentIndex {
                // leave transparent
                continue
            }
            guard colorIndex < colorTable.count else { continue }
            let c = colorTable[colorIndex]
            let di = (y * descriptor.width + x) * 4
            local[di] = c.r
            local[di + 1] = c.g
            local[di + 2] = c.b
            local[di + 3] = 255

            let ci = (py * canvasWidth + px) * 4
            canvas[ci] = c.r
            canvas[ci + 1] = c.g
            canvas[ci + 2] = c.b
            canvas[ci + 3] = 255
        }

        // Return the local frame rect as ImageData (first-frame consumers want content bounds).
        if descriptor.left == 0, descriptor.top == 0,
           descriptor.width == canvasWidth, descriptor.height == canvasHeight
        {
            return ImageData(width: canvasWidth, height: canvasHeight, rgba: canvas)
        }
        return ImageData(width: descriptor.width, height: descriptor.height, rgba: local)
    }
}

// MARK: - Internal GIF types

private struct RGB {
    var r: UInt8
    var g: UInt8
    var b: UInt8
}

private struct GraphicControl {
    var disposalMethod: Int
    var transparentColorFlag: Bool
    var delayCentiseconds: Int
    var transparentColorIndex: Int
}

private struct ImageDescriptor {
    var left: Int
    var top: Int
    var width: Int
    var height: Int
    var hasLocalColorTable: Bool
    var interlace: Bool
    var localColorTableSize: Int
}

private struct ApplicationExtension {
    var identifier: String
    var loopCount: Int
    var isNETSCAPE2: Bool
}

private enum GIFBlock {
    case graphicControl(GraphicControl)
    case applicationExtension(ApplicationExtension)
    case imageDescriptor(ImageDescriptor)
    case comment
    case unknownExtension
    case trailer
}

private struct GIFReader {
    let data: Data
    var offset: Int = 0

    var logicalScreenWidth = 0
    var logicalScreenHeight = 0
    var hasGlobalColorTable = false
    var globalColorTableSize = 0
    var backgroundColorIndex = 0

    init(data: Data) {
        self.data = data
    }

    mutating func readHeader() throws {
        guard data.count >= 13 else { throw ImageError.decodeFailed("GIF too short") }
        let sig = String(bytes: data[0..<6], encoding: .ascii) ?? ""
        guard sig == "GIF87a" || sig == "GIF89a" else {
            throw ImageError.unsupportedFormat("not a GIF")
        }
        offset = 6
        logicalScreenWidth = Int(readUInt16())
        logicalScreenHeight = Int(readUInt16())
        let packed = try readByte()
        backgroundColorIndex = Int(try readByte())
        _ = try readByte() // pixel aspect
        hasGlobalColorTable = (packed & 0x80) != 0
        let gctExp = Int(packed & 0x07)
        globalColorTableSize = hasGlobalColorTable ? 1 << (gctExp + 1) : 0
    }

    mutating func readColorTable(count: Int) throws -> [RGB] {
        var table: [RGB] = []
        table.reserveCapacity(count)
        for _ in 0..<count {
            let r = try readByte()
            let g = try readByte()
            let b = try readByte()
            table.append(RGB(r: r, g: g, b: b))
        }
        return table
    }

    mutating func nextBlock() throws -> GIFBlock? {
        guard offset < data.count else { return nil }
        let intro = try readByte()
        switch intro {
        case 0x3B:
            return .trailer
        case 0x2C:
            return .imageDescriptor(try readImageDescriptor())
        case 0x21:
            let label = try readByte()
            switch label {
            case 0xF9:
                return .graphicControl(try readGraphicControl())
            case 0xFF:
                return .applicationExtension(try readApplicationExtension())
            case 0xFE:
                _ = try readSubBlocks()
                return .comment
            default:
                _ = try readSubBlocks()
                return .unknownExtension
            }
        default:
            throw ImageError.decodeFailed("Unknown GIF block 0x\(String(intro, radix: 16))")
        }
    }

    mutating func readImageDescriptor() throws -> ImageDescriptor {
        let left = Int(readUInt16())
        let top = Int(readUInt16())
        let width = Int(readUInt16())
        let height = Int(readUInt16())
        let packed = try readByte()
        let hasLCT = (packed & 0x80) != 0
        let interlace = (packed & 0x40) != 0
        let size = hasLCT ? 1 << (Int(packed & 0x07) + 1) : 0
        return ImageDescriptor(
            left: left,
            top: top,
            width: width,
            height: height,
            hasLocalColorTable: hasLCT,
            interlace: interlace,
            localColorTableSize: size
        )
    }

    mutating func readGraphicControl() throws -> GraphicControl {
        let blockSize = try readByte()
        guard blockSize == 4 else { throw ImageError.decodeFailed("bad GCE size") }
        let packed = try readByte()
        let delay = Int(readUInt16())
        let transparentIndex = Int(try readByte())
        _ = try readByte() // terminator
        return GraphicControl(
            disposalMethod: Int((packed >> 2) & 0x07),
            transparentColorFlag: (packed & 0x01) != 0,
            delayCentiseconds: delay,
            transparentColorIndex: transparentIndex
        )
    }

    mutating func readApplicationExtension() throws -> ApplicationExtension {
        let blockSize = try readByte()
        guard blockSize == 11 else {
            _ = try readSubBlocks()
            return ApplicationExtension(identifier: "", loopCount: 0, isNETSCAPE2: false)
        }
        let idData = try readBytes(11)
        let identifier = String(bytes: idData, encoding: .ascii) ?? ""
        let sub = try readSubBlocks()
        var loop = 0
        let isNetscape = identifier.hasPrefix("NETSCAPE") || identifier.hasPrefix("ANIMEXTS")
        if isNetscape, sub.count >= 3, sub[0] == 0x01 {
            loop = Int(sub[1]) | (Int(sub[2]) << 8)
        }
        return ApplicationExtension(identifier: identifier, loopCount: loop, isNETSCAPE2: isNetscape)
    }

    mutating func readSubBlocks() throws -> Data {
        var out = Data()
        while true {
            let size = try readByte()
            if size == 0 { break }
            out.append(try readBytes(Int(size)))
        }
        return out
    }

    mutating func readByte() throws -> UInt8 {
        guard offset < data.count else { throw ImageError.decodeFailed("GIF EOF") }
        let b = data[offset]
        offset += 1
        return b
    }

    mutating func readBytes(_ count: Int) throws -> Data {
        guard offset + count <= data.count else { throw ImageError.decodeFailed("GIF EOF") }
        let slice = data[offset..<(offset + count)]
        offset += count
        return Data(slice)
    }

    mutating func readUInt16() -> UInt16 {
        let lo = UInt16(data[offset])
        let hi = UInt16(data[offset + 1])
        offset += 2
        return lo | (hi << 8)
    }
}

// MARK: - LZW

private enum GIFLZW {
    static func decompress(minCodeSize: Int, data: Data, expectedCount: Int) throws -> [UInt8] {
        guard minCodeSize >= 2, minCodeSize <= 8 else {
            throw ImageError.decodeFailed("Invalid LZW min code size")
        }
        let clearCode = 1 << minCodeSize
        let endCode = clearCode + 1
        var codeSize = minCodeSize + 1
        var nextCode = endCode + 1

        var table: [[UInt8]] = (0..<clearCode).map { [UInt8($0)] }
        table.append([]) // clear
        table.append([]) // end

        var bitBuffer: UInt32 = 0
        var bitCount = 0
        var index = 0
        var output: [UInt8] = []
        output.reserveCapacity(expectedCount)

        func readCode() -> Int? {
            while bitCount < codeSize {
                guard index < data.count else { return nil }
                bitBuffer |= UInt32(data[index]) << bitCount
                index += 1
                bitCount += 8
            }
            let mask = UInt32((1 << codeSize) - 1)
            let code = Int(bitBuffer & mask)
            bitBuffer >>= codeSize
            bitCount -= codeSize
            return code
        }

        var previous: [UInt8]?
        while let code = readCode() {
            if code == clearCode {
                table = (0..<clearCode).map { [UInt8($0)] }
                table.append([])
                table.append([])
                codeSize = minCodeSize + 1
                nextCode = endCode + 1
                previous = nil
                continue
            }
            if code == endCode {
                break
            }

            let entry: [UInt8]
            if code < table.count {
                entry = table[code]
            } else if code == nextCode, let previous {
                entry = previous + [previous[0]]
            } else {
                throw ImageError.decodeFailed("Invalid LZW code")
            }

            output.append(contentsOf: entry)

            if let previous {
                if nextCode < 4096 {
                    table.append(previous + [entry[0]])
                    nextCode += 1
                    if nextCode == (1 << codeSize) && codeSize < 12 {
                        codeSize += 1
                    }
                }
            }
            previous = entry

            if output.count >= expectedCount {
                break
            }
        }

        if output.count > expectedCount {
            return Array(output.prefix(expectedCount))
        }
        return output
    }
}
