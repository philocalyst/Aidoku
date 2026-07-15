//
//  CanvasHostImpl.swift
//  AidokuSources
//
//  CPU RGBA canvas host — complete API for page image processing hooks.
//  Pure Foundation; no UIKit / CoreImage.
//

import AidokuDomain
import Foundation

public actor CPURGBACanvasHost: CanvasHost {
    private struct Buffer {
        var width: Int
        var height: Int
        var pixels: [UInt8] // RGBA
    }

    private var nextId: Int32 = 0
    private var canvases: [Int32: Buffer] = [:]

    public init() {}

    private func store(_ buffer: Buffer) -> Int32 {
        nextId += 1
        canvases[nextId] = buffer
        return nextId
    }

    private func buffer(_ id: Int32) throws -> Buffer {
        guard let b = canvases[id] else {
            throw AidokuError.invalidData("Unknown canvas \(id)")
        }
        return b
    }

    private func offset(x: Int, y: Int, width: Int) -> Int {
        (y * width + x) * 4
    }

    public func create(width: Int, height: Int) async throws -> Int32 {
        guard width > 0, height > 0 else {
            throw AidokuError.invalidData("Canvas dimensions must be positive")
        }
        return store(Buffer(width: width, height: height, pixels: [UInt8](repeating: 0, count: width * height * 4)))
    }

    public func create(from image: RGBAImage) async throws -> Int32 {
        guard image.width > 0, image.height > 0 else {
            throw AidokuError.invalidData("Image dimensions must be positive")
        }
        guard image.pixels.count >= image.byteCount else {
            throw AidokuError.invalidData("Pixel buffer too small")
        }
        let bytes = [UInt8](image.pixels.prefix(image.byteCount))
        return store(Buffer(width: image.width, height: image.height, pixels: bytes))
    }

    public func getImage(_ canvasId: Int32) async throws -> RGBAImage {
        let b = try buffer(canvasId)
        return RGBAImage(width: b.width, height: b.height, pixels: Data(b.pixels))
    }

    public func getWidth(_ canvasId: Int32) async throws -> Int {
        try buffer(canvasId).width
    }

    public func getHeight(_ canvasId: Int32) async throws -> Int {
        try buffer(canvasId).height
    }

    public func fill(_ canvasId: Int32, r: UInt8, g: UInt8, b: UInt8, a: UInt8) async throws {
        var buf = try buffer(canvasId)
        var i = 0
        while i < buf.pixels.count {
            buf.pixels[i] = r
            buf.pixels[i + 1] = g
            buf.pixels[i + 2] = b
            buf.pixels[i + 3] = a
            i += 4
        }
        canvases[canvasId] = buf
    }

    public func setPixel(_ canvasId: Int32, x: Int, y: Int, r: UInt8, g: UInt8, b: UInt8, a: UInt8) async throws {
        var buf = try buffer(canvasId)
        guard x >= 0, y >= 0, x < buf.width, y < buf.height else {
            throw AidokuError.invalidData("Pixel out of bounds")
        }
        let o = offset(x: x, y: y, width: buf.width)
        buf.pixels[o] = r
        buf.pixels[o + 1] = g
        buf.pixels[o + 2] = b
        buf.pixels[o + 3] = a
        canvases[canvasId] = buf
    }

    public func getPixel(_ canvasId: Int32, x: Int, y: Int) async throws -> (r: UInt8, g: UInt8, b: UInt8, a: UInt8) {
        let buf = try buffer(canvasId)
        guard x >= 0, y >= 0, x < buf.width, y < buf.height else {
            throw AidokuError.invalidData("Pixel out of bounds")
        }
        let o = offset(x: x, y: y, width: buf.width)
        return (buf.pixels[o], buf.pixels[o + 1], buf.pixels[o + 2], buf.pixels[o + 3])
    }

    public func draw(
        source: Int32,
        destination: Int32,
        dx: Int,
        dy: Int,
        blend: CanvasBlendMode
    ) async throws {
        let src = try buffer(source)
        var dst = try buffer(destination)

        for y in 0..<src.height {
            let dyPos = dy + y
            guard dyPos >= 0, dyPos < dst.height else { continue }
            for x in 0..<src.width {
                let dxPos = dx + x
                guard dxPos >= 0, dxPos < dst.width else { continue }
                let so = offset(x: x, y: y, width: src.width)
                let doff = offset(x: dxPos, y: dyPos, width: dst.width)
                switch blend {
                case .copy:
                    dst.pixels[doff] = src.pixels[so]
                    dst.pixels[doff + 1] = src.pixels[so + 1]
                    dst.pixels[doff + 2] = src.pixels[so + 2]
                    dst.pixels[doff + 3] = src.pixels[so + 3]
                case .sourceOver:
                    let sa = Double(src.pixels[so + 3]) / 255.0
                    let da = Double(dst.pixels[doff + 3]) / 255.0
                    let outA = sa + da * (1 - sa)
                    guard outA > 0 else {
                        dst.pixels[doff] = 0
                        dst.pixels[doff + 1] = 0
                        dst.pixels[doff + 2] = 0
                        dst.pixels[doff + 3] = 0
                        continue
                    }
                    for c in 0..<3 {
                        let sc = Double(src.pixels[so + c])
                        let dc = Double(dst.pixels[doff + c])
                        let out = (sc * sa + dc * da * (1 - sa)) / outA
                        dst.pixels[doff + c] = UInt8(min(255, max(0, out.rounded())))
                    }
                    dst.pixels[doff + 3] = UInt8(min(255, max(0, (outA * 255).rounded())))
                }
            }
        }
        canvases[destination] = dst
    }

    public func crop(_ canvasId: Int32, x: Int, y: Int, width: Int, height: Int) async throws -> Int32 {
        let src = try buffer(canvasId)
        guard width > 0, height > 0 else {
            throw AidokuError.invalidData("Crop size must be positive")
        }
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        for row in 0..<height {
            let sy = y + row
            guard sy >= 0, sy < src.height else { continue }
            for col in 0..<width {
                let sx = x + col
                guard sx >= 0, sx < src.width else { continue }
                let so = offset(x: sx, y: sy, width: src.width)
                let doff = offset(x: col, y: row, width: width)
                pixels[doff] = src.pixels[so]
                pixels[doff + 1] = src.pixels[so + 1]
                pixels[doff + 2] = src.pixels[so + 2]
                pixels[doff + 3] = src.pixels[so + 3]
            }
        }
        return store(Buffer(width: width, height: height, pixels: pixels))
    }

    public func resize(_ canvasId: Int32, width: Int, height: Int) async throws -> Int32 {
        let src = try buffer(canvasId)
        guard width > 0, height > 0 else {
            throw AidokuError.invalidData("Resize dimensions must be positive")
        }
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        for y in 0..<height {
            let sy = min(src.height - 1, (y * src.height) / height)
            for x in 0..<width {
                let sx = min(src.width - 1, (x * src.width) / width)
                let so = offset(x: sx, y: sy, width: src.width)
                let doff = offset(x: x, y: y, width: width)
                pixels[doff] = src.pixels[so]
                pixels[doff + 1] = src.pixels[so + 1]
                pixels[doff + 2] = src.pixels[so + 2]
                pixels[doff + 3] = src.pixels[so + 3]
            }
        }
        return store(Buffer(width: width, height: height, pixels: pixels))
    }

    public func copyRow(_ canvasId: Int32, fromY: Int, toY: Int, height: Int) async throws {
        var buf = try buffer(canvasId)
        guard height > 0 else { return }
        for row in 0..<height {
            let sy = fromY + row
            let dy = toY + row
            guard sy >= 0, sy < buf.height, dy >= 0, dy < buf.height else { continue }
            let so = offset(x: 0, y: sy, width: buf.width)
            let doff = offset(x: 0, y: dy, width: buf.width)
            let rowBytes = buf.width * 4
            for i in 0..<rowBytes {
                buf.pixels[doff + i] = buf.pixels[so + i]
            }
        }
        canvases[canvasId] = buf
    }

    public func copyColumn(_ canvasId: Int32, fromX: Int, toX: Int, width: Int) async throws {
        var buf = try buffer(canvasId)
        guard width > 0 else { return }
        for y in 0..<buf.height {
            for col in 0..<width {
                let sx = fromX + col
                let dx = toX + col
                guard sx >= 0, sx < buf.width, dx >= 0, dx < buf.width else { continue }
                let so = offset(x: sx, y: y, width: buf.width)
                let doff = offset(x: dx, y: y, width: buf.width)
                buf.pixels[doff] = buf.pixels[so]
                buf.pixels[doff + 1] = buf.pixels[so + 1]
                buf.pixels[doff + 2] = buf.pixels[so + 2]
                buf.pixels[doff + 3] = buf.pixels[so + 3]
            }
        }
        canvases[canvasId] = buf
    }

    public func release(_ canvasId: Int32) async {
        canvases[canvasId] = nil
    }
}
