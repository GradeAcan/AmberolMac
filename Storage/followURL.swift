/*
 * Abandon all hope, ye who enter here.
 *
 * Here be Launch Services.
 * Here be AppKit callbacks.
 * Here be SwiftUI lifecycle interactions.
 *
 * May your optionals unwrap,
 * your delegates initialise,
 * and your windows remain singular.
 */


import AppKit
import OSLog

private let logger = Logger(
    subsystem: "com.GradeAcan.AmberolMac",
    category: "OpenWith"
)


@MainActor
class FollowURL: NSObject, NSApplicationDelegate {
    var engine: AudioEngine? //ref to an existing engine, owned by contentview
    var pendingURLs: [URL] = []

    func application(_ sender: NSApplication, openFiles filenames: [String]) {
    logger.info("application openFiles called: \(filenames.count)")
    receiveFiles(filenames.map { URL(fileURLWithPath: $0) })
    sender.reply(toOpenOrPrint: .success)
    }
    func application(_ application: NSApplication, open urls: [URL]) {
        logger.info("application open URLs called: \(urls.count)")
        receiveFiles(urls)
    }

    func application(_ sender: NSApplication, openFile filename: String) -> Bool {
        logger.info("application openFile called")
        receiveFiles([URL(fileURLWithPath: filename)])
        return true
    }
    func receiveFiles(_ urls: [URL]) {

        logger.info("receiveFiles called")

        guard let engine = engine, engine.isReady else {
            logger.warning("Engine unavailable; queuing files")
            pendingURLs.append(contentsOf: urls)
            return
        }
        logger.info("Forwarding files to AudioEngine")
        engine.addFiles(urls: urls)
    }

    func engineDidBecomeReady() {

        logger.info("engineDidBecomeReady called")
        guard let engine = engine, engine.isReady else { 
            logger.warning("Engine still unavailable")
            return 
        }

        guard !pendingURLs.isEmpty else { 
            logger.info("No pending URLs")
            return
        }
        
        logger.info("Flushing \(self.pendingURLs.count) pending URLs")
        engine.addFiles(urls: pendingURLs)
        pendingURLs.removeAll()
    }
}