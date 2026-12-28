import AVFoundation
import Foundation

/// All appends, including audio, are serialized on the capture queue. No preview
/// processing or Core Image output enters the movie writer.
final class CameraMovieWriter {
    private let writer: AVAssetWriter
    private let video: AVAssetWriterInput
    private let audio: AVAssetWriterInput?
    private var firstVideoTime: CMTime?
    private var wroteVideo = false

    init(width: Int, height: Int, includeAudio: Bool) throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("mov")
        writer = try AVAssetWriter(outputURL: url, fileType: .mov)
        video = AVAssetWriterInput(
            mediaType: .video,
            outputSettings: [
                AVVideoCodecKey: AVVideoCodecType.h264,
                AVVideoWidthKey: width,
                AVVideoHeightKey: height,
            ])
        video.expectsMediaDataInRealTime = true
        guard writer.canAdd(video) else { throw CameraFailure.movie }
        writer.add(video)

        if includeAudio {
            let sound = AVAssetWriterInput(
                mediaType: .audio,
                outputSettings: [
                    AVFormatIDKey: kAudioFormatMPEG4AAC,
                    AVSampleRateKey: 44100,
                    AVNumberOfChannelsKey: 1,
                    AVEncoderBitRateKey: 96000,
                ])
            sound.expectsMediaDataInRealTime = true
            guard writer.canAdd(sound) else { throw CameraFailure.movie }
            writer.add(sound)
            audio = sound
        } else {
            audio = nil
        }

        guard writer.startWriting() else {
            try? FileManager.default.removeItem(at: url)
            throw writer.error ?? CameraFailure.movie
        }
    }

    func append(_ sample: CMSampleBuffer, isVideo: Bool) throws {
        guard writer.status == .writing else { throw writer.error ?? CameraFailure.movie }
        guard CMSampleBufferDataIsReady(sample) else { return }
        let time = CMSampleBufferGetPresentationTimeStamp(sample)
        guard time.isNumeric else { return }

        // Audio can arrive first. Start on an actual video frame and keep the
        // sample timestamps from the common capture clock for both tracks.
        if let firstVideoTime {
            guard time >= firstVideoTime else { return }
        } else {
            guard isVideo else { return }
            writer.startSession(atSourceTime: time)
            firstVideoTime = time
        }
        guard isVideo || wroteVideo, let input = isVideo ? video : audio,
            input.isReadyForMoreMediaData
        else { return }
        guard input.append(sample) else { throw writer.error ?? CameraFailure.movie }
        if isVideo { wroteVideo = true }
    }

    func finish(error: Error?, completion: @escaping (Result<URL, Error>) -> Void) {
        let url = writer.outputURL
        guard error == nil, wroteVideo, writer.status == .writing else {
            let reason = error ?? writer.error ?? CameraFailure.movie
            if writer.status == .writing {
                writer.cancelWriting()
            }
            try? FileManager.default.removeItem(at: url)
            completion(.failure(reason))
            return
        }

        video.markAsFinished()
        audio?.markAsFinished()
        writer.finishWriting { [writer] in
            if writer.status == .completed {
                completion(.success(url))
            } else {
                try? FileManager.default.removeItem(at: url)
                completion(.failure(writer.error ?? CameraFailure.movie))
            }
        }
    }
}
