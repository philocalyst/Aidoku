//
//  MultiArrayModel.swift
//  AidokuUpscale
//
//  CoreML multiarray (float buffer) models — ported from Shared/Upscaling/MultiArrayModel.
//  Operates on PixelImage; no Metal required (Accelerate + CoreML only).
//
//  References:
//  - https://github.com/nagadomi/nunif/tree/master/waifu2x
//  - https://github.com/imxieyi/waifu2x-ios
//

#if canImport(CoreML)
import Accelerate
import CoreML
import Foundation

/// Tile-based multiarray CoreML upscale (waifu2x-style).
public final class MultiArrayModel: ImageProcessingModel, @unchecked Sendable {
    private let mlmodel: MLModel
    private let inputName: String
    private let outputName: String
    private let shape: [NSNumber]
    private let blockSize: Int
    private let shrinkSize: Int
    private let scale: Int

    public required init?(model: MLModel, config: [String: Any]) {
        self.mlmodel = model
        self.inputName = (config["inputName"] as? String) ?? "input"
        self.outputName = (config["outputName"] as? String) ?? "output"
        self.blockSize = (config["blockSize"] as? Int) ?? 256
        self.shrinkSize = (config["shrinkSize"] as? Int) ?? 0
        self.scale = (config["scale"] as? Int) ?? 2
        if let customShape = config["shape"] as? [Int] {
            self.shape = customShape.map { NSNumber(value: $0) }
        } else {
            let bs = (config["blockSize"] as? Int) ?? 256
            self.shape = [1, 3, NSNumber(value: bs), NSNumber(value: bs)]
        }
    }

    public func process(_ image: PixelImage) async throws -> PixelImage {
        let width = image.width
        let height = image.height
        let channels = PixelImage.bytesPerPixel
        let tile = blockSize - shrinkSize * 2
        guard tile > 0 else {
            throw UpscaleError.invalidImage("blockSize must exceed 2 * shrinkSize")
        }

        let outScale = scale
        let outWidth = width * outScale
        let outHeight = height * outScale
        let outBlockSize = tile * outScale
        let blockAndShrink = tile + 2 * shrinkSize
        let channelStride = blockAndShrink * blockAndShrink

        guard let inputBuffer = try? MLMultiArray(shape: shape, dataType: .float32) else {
            throw UpscaleError.modelLoadFailed("Unable to allocate MLMultiArray input buffer")
        }

        let expanded = image.expandRGBFloat(shrinkSize: shrinkSize)
        let expwidth = width + 2 * shrinkSize
        let expheight = height + 2 * shrinkSize
        let rects = Self.calculateRects(width: width, height: height, blockSize: tile)

        // Sequential tile pass — structured for clarity and Swift 6 Sendable safety.
        // (No DispatchSemaphore / Metal; CoreML prediction is the only Apple dependency.)
        var imgData = [UInt8](repeating: 0, count: outWidth * outHeight * channels)

        for rect in rects {
            let x = rect.x
            let y = rect.y
            let floatPtr = inputBuffer.dataPointer.assumingMemoryBound(to: Float32.self)

            for yExp in y..<(y + blockAndShrink) where yExp >= 0 {
                for xExp in x..<(x + blockAndShrink) where xExp >= 0 {
                    let baseIdx = (yExp - y) * blockAndShrink + (xExp - x)
                    floatPtr[baseIdx] = expanded[yExp * expwidth + xExp]
                    floatPtr[baseIdx + channelStride] = expanded[
                        yExp * expwidth + xExp + expwidth * expheight
                    ]
                    floatPtr[baseIdx + channelStride * 2] = expanded[
                        yExp * expwidth + xExp + expwidth * expheight * 2
                    ]
                }
            }

            guard let prediction = try mlmodel.prediction(
                inputName: inputName,
                outputName: outputName,
                input: inputBuffer
            ) else {
                throw UpscaleError.processingFailed("Multiarray model returned no output")
            }

            let originX = rect.x * outScale
            let originY = rect.y * outScale
            let dataPointer = prediction.dataPointer.assumingMemoryBound(to: Float32.self)

            for channel in 0..<3 {
                let channelOffset = outBlockSize * outBlockSize * channel
                let src = dataPointer.advanced(by: channelOffset)
                let count = outBlockSize * outBlockSize
                var tempBlock = [UInt8](repeating: 0, count: count)
                Self.normalizeAccelerate(src, &tempBlock, count: count)

                for srcY in 0..<outBlockSize {
                    for srcX in 0..<outBlockSize {
                        let destX = originX + srcX
                        let destY = originY + srcY
                        guard destX >= 0, destX < outWidth, destY >= 0, destY < outHeight else {
                            continue
                        }
                        let destIndex = (destY * outWidth + destX) * channels + channel
                        let srcIndex = srcY * outBlockSize + srcX
                        imgData[destIndex] = tempBlock[srcIndex]
                        imgData[(destY * outWidth + destX) * channels + 3] = 255
                    }
                }
            }

            // Yield so long-running upscales remain cancellable on the cooperative pool.
            await Task.yield()
        }

        return try PixelImage(
            width: outWidth,
            height: outHeight,
            bytesPerRow: outWidth * channels,
            rgba: imgData
        )
    }

    // MARK: - Helpers

    private static func normalizeAccelerate(
        _ src: UnsafePointer<Float32>,
        _ dst: UnsafeMutablePointer<UInt8>,
        count: Int
    ) {
        var scale: Float32 = 255
        var minVal: Float32 = 0
        var maxVal: Float32 = 255
        var tempMul = [Float32](repeating: 0, count: count)
        var tempClip = [Float32](repeating: 0, count: count)
        vDSP_vsmul(src, 1, &scale, &tempMul, 1, vDSP_Length(count))
        vDSP_vclip(&tempMul, 1, &minVal, &maxVal, &tempClip, 1, vDSP_Length(count))
        vDSP_vfixu8(&tempClip, 1, dst, 1, vDSP_Length(count))
    }

    private static func calculateRects(width: Int, height: Int, blockSize: Int) -> [TileRect] {
        var rects: [TileRect] = []
        guard blockSize > 0 else { return rects }

        let numW = width / blockSize
        let numH = height / blockSize
        let remW = width % blockSize
        let remH = height % blockSize

        for i in 0..<numW {
            for j in 0..<numH {
                rects.append(TileRect(x: i * blockSize, y: j * blockSize))
            }
        }
        if remW > 0 {
            for j in 0..<numH {
                rects.append(TileRect(x: max(0, width - blockSize), y: j * blockSize))
            }
        }
        if remH > 0 {
            for i in 0..<numW {
                rects.append(TileRect(x: i * blockSize, y: max(0, height - blockSize)))
            }
        }
        if remW > 0 && remH > 0 {
            rects.append(TileRect(x: max(0, width - blockSize), y: max(0, height - blockSize)))
        }
        if rects.isEmpty {
            rects.append(TileRect(x: 0, y: 0))
        }
        return rects
    }
}

// MARK: - Tile geometry

private struct TileRect: Sendable {
    var x: Int
    var y: Int
}

// MARK: - Expand RGB float from PixelImage

private extension PixelImage {
    /// Expand image by `shrinkSize` and return planar RGB float samples in `[0,1]` (+eta).
    func expandRGBFloat(shrinkSize: Int) -> [Float] {
        let clipEta8: Float = 0.00196078411
        let exwidth = width + 2 * shrinkSize
        let exheight = height + 2 * shrinkSize
        let mainW = width
        let mainH = height

        var rArr = [Float](repeating: 0, count: mainW * mainH)
        var gArr = [Float](repeating: 0, count: mainW * mainH)
        var bArr = [Float](repeating: 0, count: mainW * mainH)

        for y in 0..<mainH {
            for x in 0..<mainW {
                let srcIndex = y * bytesPerRow + x * PixelImage.bytesPerPixel
                let dst = y * mainW + x
                rArr[dst] = Float(rgba[srcIndex]) / 255 + clipEta8
                gArr[dst] = Float(rgba[srcIndex + 1]) / 255 + clipEta8
                bArr[dst] = Float(rgba[srcIndex + 2]) / 255 + clipEta8
            }
        }

        var arr = [Float](repeating: 0, count: 3 * exwidth * exheight)
        let mainOffsetX = shrinkSize
        let mainOffsetY = shrinkSize

        for channel in 0..<3 {
            let srcArr = channel == 0 ? rArr : (channel == 1 ? gArr : bArr)
            for y in 0..<mainH {
                let srcRow = y * mainW
                let dstStart = (channel * exwidth * exheight) + (mainOffsetY + y) * exwidth + mainOffsetX
                for x in 0..<mainW {
                    arr[dstStart + x] = srcArr[srcRow + x]
                }
            }
        }

        func fillRegion(channel: Int, xRange: Range<Int>, yRange: Range<Int>, value: Float) {
            let base = channel * exwidth * exheight
            for y in yRange {
                let rowStart = base + y * exwidth
                for x in xRange {
                    arr[rowStart + x] = value
                }
            }
        }

        guard shrinkSize > 0, mainW > 0, mainH > 0 else { return arr }

        let corners: [(r: Float, g: Float, b: Float, xRange: Range<Int>, yRange: Range<Int>)] = [
            (
                rArr[0] - clipEta8,
                gArr[0] - clipEta8,
                bArr[0] - clipEta8,
                0..<shrinkSize,
                0..<shrinkSize
            ),
            (
                rArr[mainW - 1] - clipEta8,
                gArr[mainW - 1] - clipEta8,
                bArr[mainW - 1] - clipEta8,
                width + shrinkSize..<width + 2 * shrinkSize,
                0..<shrinkSize
            ),
            (
                rArr[(mainH - 1) * mainW] - clipEta8,
                gArr[(mainH - 1) * mainW] - clipEta8,
                bArr[(mainH - 1) * mainW] - clipEta8,
                0..<shrinkSize,
                height + shrinkSize..<height + 2 * shrinkSize
            ),
            (
                rArr[mainW * mainH - 1] - clipEta8,
                gArr[mainW * mainH - 1] - clipEta8,
                bArr[mainW * mainH - 1] - clipEta8,
                width + shrinkSize..<width + 2 * shrinkSize,
                height + shrinkSize..<height + 2 * shrinkSize
            ),
        ]
        for corner in corners {
            fillRegion(channel: 0, xRange: corner.xRange, yRange: corner.yRange, value: corner.r)
            fillRegion(channel: 1, xRange: corner.xRange, yRange: corner.yRange, value: corner.g)
            fillRegion(channel: 2, xRange: corner.xRange, yRange: corner.yRange, value: corner.b)
        }

        for x in 0..<width {
            let xx = x + shrinkSize
            let top = (rArr[x] - clipEta8, gArr[x] - clipEta8, bArr[x] - clipEta8)
            let botIdx = (mainH - 1) * mainW + x
            let bot = (rArr[botIdx] - clipEta8, gArr[botIdx] - clipEta8, bArr[botIdx] - clipEta8)
            fillRegion(channel: 0, xRange: xx..<xx + 1, yRange: 0..<shrinkSize, value: top.0)
            fillRegion(channel: 1, xRange: xx..<xx + 1, yRange: 0..<shrinkSize, value: top.1)
            fillRegion(channel: 2, xRange: xx..<xx + 1, yRange: 0..<shrinkSize, value: top.2)
            fillRegion(
                channel: 0,
                xRange: xx..<xx + 1,
                yRange: height + shrinkSize..<height + 2 * shrinkSize,
                value: bot.0
            )
            fillRegion(
                channel: 1,
                xRange: xx..<xx + 1,
                yRange: height + shrinkSize..<height + 2 * shrinkSize,
                value: bot.1
            )
            fillRegion(
                channel: 2,
                xRange: xx..<xx + 1,
                yRange: height + shrinkSize..<height + 2 * shrinkSize,
                value: bot.2
            )
        }

        for y in 0..<height {
            let yy = y + shrinkSize
            let left = (
                rArr[y * mainW] - clipEta8,
                gArr[y * mainW] - clipEta8,
                bArr[y * mainW] - clipEta8
            )
            let rightIdx = y * mainW + mainW - 1
            let right = (
                rArr[rightIdx] - clipEta8,
                gArr[rightIdx] - clipEta8,
                bArr[rightIdx] - clipEta8
            )
            fillRegion(channel: 0, xRange: 0..<shrinkSize, yRange: yy..<yy + 1, value: left.0)
            fillRegion(channel: 1, xRange: 0..<shrinkSize, yRange: yy..<yy + 1, value: left.1)
            fillRegion(channel: 2, xRange: 0..<shrinkSize, yRange: yy..<yy + 1, value: left.2)
            fillRegion(
                channel: 0,
                xRange: width + shrinkSize..<width + 2 * shrinkSize,
                yRange: yy..<yy + 1,
                value: right.0
            )
            fillRegion(
                channel: 1,
                xRange: width + shrinkSize..<width + 2 * shrinkSize,
                yRange: yy..<yy + 1,
                value: right.1
            )
            fillRegion(
                channel: 2,
                xRange: width + shrinkSize..<width + 2 * shrinkSize,
                yRange: yy..<yy + 1,
                value: right.2
            )
        }

        return arr
    }
}

// MARK: - ML helpers

private final class MLInput: MLFeatureProvider, @unchecked Sendable {
    var input: MLMultiArray
    var featureNames: Set<String>

    func featureValue(for featureName: String) -> MLFeatureValue? {
        MLFeatureValue(multiArray: input)
    }

    init(name: String, input: MLMultiArray) {
        self.input = input
        self.featureNames = [name]
    }
}

private extension MLModel {
    func prediction(
        inputName: String,
        outputName: String,
        input: MLMultiArray
    ) throws -> MLMultiArray? {
        let inputProvider = MLInput(name: inputName, input: input)
        let outFeatures = try self.prediction(from: inputProvider)
        return outFeatures.featureValue(for: outputName)?.multiArrayValue
    }
}
#endif
