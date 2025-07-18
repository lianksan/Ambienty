import Foundation
import SwiftUI

enum ResourceState: Equatable {
    case bundled
    case notDownloaded
    case downloading
    case downloaded
}

final class OnDemandResourceManager: ObservableObject {
    @Published private var states: [String: ResourceState] = [:]
    private var requests: [String: NSBundleResourceRequest] = [:]

    init(sounds: [Sound]) {
        // Set default state for each sound tag
        for sound in sounds {
            if let tag = sound.odrTag {
                states[tag] = .notDownloaded
            }
        }
    }

    func state(for sound: Sound) -> ResourceState {
        guard let tag = sound.odrTag else { return .bundled }
        return states[tag] ?? .notDownloaded
    }

    func requestResources(for sound: Sound, completion: @escaping (Bool) -> Void) {
        guard let tag = sound.odrTag else {
            completion(true)
            return
        }
        let current = states[tag] ?? .notDownloaded
        if current == .downloaded {
            completion(true)
            return
        }
        states[tag] = .downloading
        let request = NSBundleResourceRequest(tags: [tag])
        requests[tag] = request
        request.beginAccessingResources { [weak self] error in
            DispatchQueue.main.async {
                if error == nil {
                    self?.states[tag] = .downloaded
                    completion(true)
                } else {
                    self?.states[tag] = .notDownloaded
                    completion(false)
                }
            }
        }
    }

    func removeResources(for sound: Sound) {
        guard let tag = sound.odrTag else { return }
        if let request = requests[tag] {
            request.endAccessingResources()
        } else {
            let request = NSBundleResourceRequest(tags: [tag])
            request.endAccessingResources()
        }
        states[tag] = .notDownloaded
    }
}
