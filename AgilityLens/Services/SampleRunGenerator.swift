import AVFoundation
import CoreGraphics
import Foundation
import UIKit

enum SampleRunGenerator {
    static let sampleVideoFilename = "agilitylens_sample_run_v1.mp4"

    private struct SampleObstacleSpec {
        let number: Int
        let type: String
        let startSec: Double
        let endSec: Double
        let status: TrafficLightStatus
        let confidence: ConfidenceLevel
        let faultDetail: String?
        let handlingNote: String
    }

    private static let sampleDurationSec: Double = 24.0

    private static let specs: [SampleObstacleSpec] = [
        SampleObstacleSpec(
            number: 1,
            type: "Wing Jump",
            startSec: 1.0,
            endSec: 2.3,
            status: .green,
            confidence: .high,
            faultDetail: nil,
            handlingNote: "Clean lead-out release; dog holds straight line over jump #1."
        ),
        SampleObstacleSpec(
            number: 2,
            type: "Curved Tunnel",
            startSec: 2.5,
            endSec: 4.8,
            status: .green,
            confidence: .high,
            faultDetail: nil,
            handlingNote: "Strong commitment cue before entry; handler moves ahead for exit wrap."
        ),
        SampleObstacleSpec(
            number: 3,
            type: "Wing Jump (Wrap Left)",
            startSec: 5.1,
            endSec: 6.4,
            status: .green,
            confidence: .high,
            faultDetail: nil,
            handlingNote: "Tight backside wrap; timely shoulder rotation kept arc under 1.2m."
        ),
        SampleObstacleSpec(
            number: 4,
            type: "Dogwalk",
            startSec: 6.8,
            endSec: 9.7,
            status: .orange,
            confidence: .medium,
            faultDetail: "Possible missed down-contact yellow zone on exit stride.",
            handlingNote: "Handler accelerated early at apex, causing dog to leap from upper yellow."
        ),
        SampleObstacleSpec(
            number: 5,
            type: "Single Jump",
            startSec: 10.1,
            endSec: 11.4,
            status: .orange,
            confidence: .high,
            faultDetail: "Audible bar knock & drop on hind legs at 10.8s.",
            handlingNote: "Late 'check' verbal cue arrived after takeoff; dog jumped flat off the dogwalk."
        ),
        SampleObstacleSpec(
            number: 6,
            type: "12 Weave Poles",
            startSec: 11.8,
            endSec: 15.2,
            status: .green,
            confidence: .high,
            faultDetail: nil,
            handlingNote: "Independent 2x2 entry at speed; clean rhythm through all 12 poles."
        ),
        SampleObstacleSpec(
            number: 7,
            type: "A-Frame",
            startSec: 15.6,
            endSec: 17.8,
            status: .green,
            confidence: .high,
            faultDetail: nil,
            handlingNote: "Solid running contact hit deep in the yellow zone."
        ),
        SampleObstacleSpec(
            number: 8,
            type: "Tunnel (Discrimination)",
            startSec: 18.2,
            endSec: 20.1,
            status: .red,
            confidence: .high,
            faultDetail: "Wrong tunnel entry — dog took the near off-course entry instead of jump #8.",
            handlingNote: "Handler chest faced the tunnel mouth during blind cross; verbal cue came 0.4s late."
        ),
        SampleObstacleSpec(
            number: 9,
            type: "Spread Jump (Finish)",
            startSec: 20.8,
            endSec: 22.8,
            status: .green,
            confidence: .high,
            faultDetail: nil,
            handlingNote: "Recovered cleanly and finished with full extension through the timing gates."
        )
    ]

    /// Creates a realistic mock `AgilityRun` backed by a locally synthesized MP4 video (with audio cues).
    static func createSampleRun(profile: HandlerProfile) async throws -> AgilityRun {
        let videoURL = MediaStorageService.url(forRelativePath: sampleVideoFilename)
        if !FileManager.default.fileExists(atPath: videoURL.path) {
            try await generateSampleVideo(at: videoURL)
        }

        let obstacles = specs.map { spec in
            ObstacleResult(
                sequenceNumber: spec.number,
                obstacleType: spec.type,
                startSec: spec.startSec,
                endSec: spec.endSec,
                aiStatus: spec.status,
                confidence: spec.confidence,
                faultDetail: spec.faultDetail,
                handlingNote: spec.handlingNote
            )
        }

        let coaching = CoachingFeedback(
            crossMechanics: "Your front cross after Tunnel #2 (4.6s) was crisp and gave your dog early collection information for Jump #3. However, the blind cross approaching Discrimination #8 (18.0s) turned your shoulders toward the off-course tunnel mouth—switching to an early rear cross or a sharper deceleration before the A-Frame exit would protect the jump line.",
            cueTimingAndAudio: "Audio analysis shows your 'Wrap!' cue at 4.9s landed right before commitment—ideal timing. On Jump #5 (10.5s), the 'Check!' verbal cue occurred 0.3s after takeoff, immediately followed by the audible bar drop at 10.8s. Deliver collection cues 2 strides prior to takeoff off high-speed contacts.",
            courseLineEfficiency: "Opening sequence (#1–#3) and Weaves (#6) were tight and fast, saving ~0.8s over a standard arc. The early handler motion on the Dogwalk (#4) and the off-course tunnel pull at #8 cost roughly 2.4s in recovery.",
            strengths: [
                TimestampedPoint(
                    title: "Clean Lead-Out & Tunnel Commitment",
                    detail: "Early verbal 'Tunnel!' cue at 2.3s allowed you to get 4 meters ahead for the exit wrap.",
                    timestampSec: 2.3
                ),
                TimestampedPoint(
                    title: "Tight Backside Wrap on #3",
                    detail: "Deceleration and inside shoulder rotation kept the landing turn compact without drifting.",
                    timestampSec: 5.3
                ),
                TimestampedPoint(
                    title: "Independent Weave Entry at Speed",
                    detail: "Dog found the correct entry cleanly from a 45° angle while you moved down the line.",
                    timestampSec: 12.0
                )
            ],
            topImprovements: [
                TimestampedPoint(
                    title: "Hold Position Past Dogwalk Apex",
                    detail: "Stepping forward at 8.4s pulled the dog's stride long across the yellow contact zone. Hold neutral shoulders until hind feet clear the down-plank.",
                    timestampSec: 8.4
                ),
                TimestampedPoint(
                    title: "Earlier Collection Cue Before Jump #5",
                    detail: "Cue 'Check!' as the dog exits the dogwalk (9.6s) rather than at takeoff (10.5s) to prevent flat jumping and bar drops.",
                    timestampSec: 10.4
                ),
                TimestampedPoint(
                    title: "Protect Jump #8 at Tunnel Discrimination",
                    detail: "Your blind cross opened the tunnel line at 18.1s. Stay on the dog's side with a decelerating front cross or clear verbal 'Jump!' before A-Frame exit.",
                    timestampSec: 18.1
                )
            ]
        )

        let manifestItems = specs.map {
            CourseManifestItem(number: $0.number, obstacleType: $0.type, notes: $0.status == .red ? "Watch tunnel discrimination" : "")
        }
        let manifestData = try? JSONEncoder().encode(manifestItems)

        return AgilityRun(
            title: "Sample FCI Jumping/Agility Run (Mock)",
            createdAt: Date(),
            videoRelativePath: sampleVideoFilename,
            mapImageRelativePath: nil,
            isMockRun: true,
            modelUsed: "\(profile.selectedModel.rawValue) (mock)",
            fpsUsed: profile.videoFPS,
            rulesetSnapshot: profile.summarySnapshot,
            runSummary: "High-drive run with strong opening wraps and crisp weave poles, offset by a flat jump bar drop (#5), a borderline running dogwalk exit (#4), and an off-course tunnel pull at the #8 discrimination.",
            courseManifestData: manifestData,
            obstacles: obstacles,
            coaching: coaching
        )
    }

    // MARK: - Synthetic MP4 Generator (Video + Audio Cues)

    private static func generateSampleVideo(at outputURL: URL) async throws {
        try await Task.detached(priority: .userInitiated) {
            if FileManager.default.fileExists(atPath: outputURL.path) {
                try FileManager.default.removeItem(at: outputURL)
            }

            let width = 640
            let height = 360
            let fps: Int32 = 15
            let totalFrames = Int(sampleDurationSec) * Int(fps)

            let writer = try AVAssetWriter(outputURL: outputURL, fileType: .mp4)

            let videoSettings: [String: Any] = [
                AVVideoCodecKey: AVVideoCodecType.h264,
                AVVideoWidthKey: width,
                AVVideoHeightKey: height,
                AVVideoCompressionPropertiesKey: [
                    AVVideoAverageBitRateKey: 1_200_000,
                    AVVideoProfileLevelKey: AVVideoProfileLevelH264BaselineAutoLevel
                ]
            ]
            let videoInput = AVAssetWriterInput(mediaType: .video, outputSettings: videoSettings)
            videoInput.expectsMediaDataInRealTime = false

            let adaptor = AVAssetWriterInputPixelBufferAdaptor(
                assetWriterInput: videoInput,
                sourcePixelBufferAttributes: [
                    kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32ARGB,
                    kCVPixelBufferWidthKey as String: width,
                    kCVPixelBufferHeightKey as String: height
                ]
            )

            let sampleRate: Double = 44_100
            let audioSettings: [String: Any] = [
                AVFormatIDKey: kAudioFormatMPEG4AAC,
                AVSampleRateKey: sampleRate,
                AVNumberOfChannelsKey: 1,
                AVEncoderBitRateKey: 64_000
            ]
            let audioInput = AVAssetWriterInput(mediaType: .audio, outputSettings: audioSettings)
            audioInput.expectsMediaDataInRealTime = false

            guard writer.canAdd(videoInput), writer.canAdd(audioInput) else {
                throw NSError(domain: "SampleRunGenerator", code: 1, userInfo: [NSLocalizedDescriptionKey: "Could not configure sample video writer."])
            }
            writer.add(videoInput)
            writer.add(audioInput)

            writer.startWriting()
            writer.startSession(atSourceTime: .zero)

            // Write video frames
            for frameIndex in 0..<totalFrames {
                while !videoInput.isReadyForMoreMediaData {
                    Thread.sleep(forTimeInterval: 0.005)
                }
                let timeSec = Double(frameIndex) / Double(fps)
                let presentationTime = CMTime(value: CMTimeValue(frameIndex), timescale: fps)
                if let buffer = renderFrame(width: width, height: height, timeSec: timeSec) {
                    adaptor.append(buffer, withPresentationTime: presentationTime)
                }
            }
            videoInput.markAsFinished()

            // Write synthesized audio track (subtle verbal-cue tones + bar-drop click at 10.8s)
            try writeAudioTrack(to: audioInput, durationSec: sampleDurationSec, sampleRate: sampleRate)
            audioInput.markAsFinished()

            await writer.finishWriting()
            if writer.status == .failed, let error = writer.error {
                throw error
            }
        }.value
    }

    private static func renderFrame(width: Int, height: Int, timeSec: Double) -> CVPixelBuffer? {
        var pixelBuffer: CVPixelBuffer?
        let status = CVPixelBufferCreate(
            kCFAllocatorDefault,
            width,
            height,
            kCVPixelFormatType_32ARGB,
            [
                kCVPixelBufferCGImageCompatibilityKey as String: true,
                kCVPixelBufferCGBitmapContextCompatibilityKey as String: true
            ] as CFDictionary,
            &pixelBuffer
        )
        guard status == kCVReturnSuccess, let buffer = pixelBuffer else { return nil }

        CVPixelBufferLockBaseAddress(buffer, [])
        defer { CVPixelBufferUnlockBaseAddress(buffer, []) }

        guard let context = CGContext(
            data: CVPixelBufferGetBaseAddress(buffer),
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: CVPixelBufferGetBytesPerRow(buffer),
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue
        ) else {
            return nil
        }

        // Flip to UIKit coordinates for easy text drawing
        UIGraphicsPushContext(context)
        defer { UIGraphicsPopContext() }

        let rect = CGRect(x: 0, y: 0, width: width, height: height)

        // Arena turf background
        UIColor(red: 0.09, green: 0.20, blue: 0.14, alpha: 1.0).setFill()
        context.fill(rect)

        // Subtle turf yardage lines
        UIColor(white: 1.0, alpha: 0.08).setStroke()
        context.setLineWidth(1.5)
        for x in stride(from: 60, to: width, by: 80) {
            context.move(to: CGPoint(x: x, y: 0))
            context.addLine(to: CGPoint(x: x, y: height))
        }
        context.strokePath()

        let activeSpec = specs.first { timeSec >= $0.startSec && timeSec <= $0.endSec }

        // Top HUD bar
        UIColor(white: 0.0, alpha: 0.55).setFill()
        context.fill(CGRect(x: 0, y: 0, width: width, height: 52))

        let titleAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 16, weight: .bold),
            .foregroundColor: UIColor.white
        ]
        "AGILITYLENS • MOCK RUN PREVIEW".draw(at: CGPoint(x: 20, y: 16), withAttributes: titleAttrs)

        let timerAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.monospacedDigitSystemFont(ofSize: 18, weight: .semibold),
            .foregroundColor: UIColor.systemGreen
        ]
        let timeStr = TimeFormatting.formatPlayerTime(timeSec)
        timeStr.draw(at: CGPoint(x: width - 125, y: 15), withAttributes: timerAttrs)

        // Animated dog runner dot along a figure-8 course path
        let progress = timeSec / sampleDurationSec
        let angle = progress * .pi * 2.0
        let dogX = CGFloat(width) * 0.5 + cos(angle) * 210
        let dogY = CGFloat(height) * 0.56 + sin(angle * 2.0) * 75

        // Course path guide
        UIColor(white: 1.0, alpha: 0.16).setStroke()
        let path = UIBezierPath()
        for step in 0...80 {
            let p = Double(step) / 80.0
            let a = p * .pi * 2.0
            let px = CGFloat(width) * 0.5 + cos(a) * 210
            let py = CGFloat(height) * 0.56 + sin(a * 2.0) * 75
            if step == 0 { path.move(to: CGPoint(x: px, y: py)) }
            else { path.addLine(to: CGPoint(x: px, y: py)) }
        }
        path.lineWidth = 3
        path.stroke()

        // Dog marker
        let markerColor: UIColor
        if let activeSpec {
            switch activeSpec.status {
            case .green: markerColor = .systemGreen
            case .orange: markerColor = .systemOrange
            case .red: markerColor = .systemRed
            }
        } else {
            markerColor = .systemTeal
        }
        markerColor.setFill()
        context.fillEllipse(in: CGRect(x: dogX - 11, y: dogY - 11, width: 22, height: 22))
        UIColor.white.setStroke()
        context.setLineWidth(2.5)
        context.strokeEllipse(in: CGRect(x: dogX - 11, y: dogY - 11, width: 22, height: 22))

        // Center obstacle callout card
        let cardRect = CGRect(x: 24, y: height - 96, width: width - 48, height: 74)
        UIColor(white: 0.0, alpha: 0.65).setFill()
        UIBezierPath(roundedRect: cardRect, cornerRadius: 12).fill()

        if let spec = activeSpec {
            let badgeRect = CGRect(x: cardRect.minX + 14, y: cardRect.minY + 17, width: 40, height: 40)
            markerColor.setFill()
            UIBezierPath(ovalIn: badgeRect).fill()

            let numAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 18, weight: .bold),
                .foregroundColor: UIColor.white
            ]
            let numStr = "\(spec.number)"
            let numSize = numStr.size(withAttributes: numAttrs)
            numStr.draw(
                at: CGPoint(x: badgeRect.midX - numSize.width / 2, y: badgeRect.midY - numSize.height / 2),
                withAttributes: numAttrs
            )

            let obsAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 18, weight: .bold),
                .foregroundColor: UIColor.white
            ]
            "#\(spec.number) \(spec.type)".draw(at: CGPoint(x: badgeRect.maxX + 14, y: cardRect.minY + 14), withAttributes: obsAttrs)

            let subAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 13, weight: .medium),
                .foregroundColor: UIColor(white: 0.88, alpha: 1.0)
            ]
            let subtitle = spec.faultDetail ?? spec.handlingNote
            (subtitle as NSString).draw(
                in: CGRect(x: badgeRect.maxX + 14, y: cardRect.minY + 40, width: cardRect.width - 80, height: 26),
                withAttributes: subAttrs
            )
        } else {
            let transitAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 16, weight: .semibold),
                .foregroundColor: UIColor(white: 0.85, alpha: 1.0)
            ]
            "In transition between obstacles...".draw(at: CGPoint(x: cardRect.minX + 20, y: cardRect.midY - 10), withAttributes: transitAttrs)
        }

        return buffer
    }

    private static func writeAudioTrack(to audioInput: AVAssetWriterInput, durationSec: Double, sampleRate: Double) throws {
        var asbd = AudioStreamBasicDescription(
            mSampleRate: sampleRate,
            mFormatID: kAudioFormatLinearPCM,
            mFormatFlags: kAudioFormatFlagIsSignedInteger | kAudioFormatFlagIsPacked,
            mBytesPerPacket: 2,
            mFramesPerPacket: 1,
            mBytesPerFrame: 2,
            mChannelsPerFrame: 1,
            mBitsPerChannel: 16,
            mReserved: 0
        )

        var formatDesc: CMAudioFormatDescription?
        let descStatus = CMAudioFormatDescriptionCreate(
            allocator: kCFAllocatorDefault,
            asbd: &asbd,
            layoutSize: 0,
            layout: nil,
            magicCookieSize: 0,
            magicCookie: nil,
            extensions: nil,
            formatDescriptionOut: &formatDesc
        )
        guard descStatus == noErr, let formatDescription = formatDesc else { return }

        let totalSamples = Int(durationSec * sampleRate)
        let chunkSize = 4096
        let cueTimes: [(time: Double, freq: Double, duration: Double)] = [
            (2.3, 660, 0.12),   // Verbal "Tunnel!"
            (4.9, 784, 0.12),   // Verbal "Wrap!"
            (10.5, 587, 0.10),  // Late "Check!"
            (10.8, 220, 0.18),  // Bar drop low thud
            (18.1, 440, 0.15)   // Discrimination cue
        ]

        var sampleOffset = 0
        while sampleOffset < totalSamples {
            while !audioInput.isReadyForMoreMediaData {
                Thread.sleep(forTimeInterval: 0.005)
            }

            let count = min(chunkSize, totalSamples - sampleOffset)
            var samples = [Int16](repeating: 0, count: count)

            for i in 0..<count {
                let t = Double(sampleOffset + i) / sampleRate
                var value: Double = 0.0
                for cue in cueTimes {
                    if t >= cue.time && t <= cue.time + cue.duration {
                        let env = sin(.pi * (t - cue.time) / cue.duration)
                        value += sin(2.0 * .pi * cue.freq * t) * env * 0.25
                    }
                }
                samples[i] = Int16(max(-1.0, min(1.0, value)) * Double(Int16.max))
            }

            let byteCount = count * MemoryLayout<Int16>.size
            var blockBuffer: CMBlockBuffer?
            CMBlockBufferCreateWithMemoryBlock(
                allocator: kCFAllocatorDefault,
                memoryBlock: nil,
                blockLength: byteCount,
                blockAllocator: kCFAllocatorDefault,
                customBlockSource: nil,
                offsetToData: 0,
                dataLength: byteCount,
                flags: 0,
                blockBufferOut: &blockBuffer
            )

            guard let buffer = blockBuffer else { break }
            samples.withUnsafeBytes { rawPtr in
                if let base = rawPtr.baseAddress {
                    CMBlockBufferReplaceDataBytes(
                        with: base,
                        blockBuffer: buffer,
                        offsetIntoDestination: 0,
                        dataLength: byteCount
                    )
                }
            }

            var timing = CMSampleTimingInfo(
                duration: CMTime(value: 1, timescale: CMTimeScale(sampleRate)),
                presentationTimeStamp: CMTime(value: CMTimeValue(sampleOffset), timescale: CMTimeScale(sampleRate)),
                decodeTimeStamp: .invalid
            )

            var sampleBuffer: CMSampleBuffer?
            CMSampleBufferCreate(
                allocator: kCFAllocatorDefault,
                dataBuffer: buffer,
                dataReady: true,
                makeDataReadyCallback: nil,
                refcon: nil,
                formatDescription: formatDescription,
                sampleCount: count,
                sampleTimingEntryCount: 1,
                sampleTimingArray: &timing,
                sampleSizeEntryCount: 0,
                sampleSizeArray: nil,
                sampleBufferOut: &sampleBuffer
            )

            if let sb = sampleBuffer {
                audioInput.append(sb)
            }
            sampleOffset += count
        }
    }
}
