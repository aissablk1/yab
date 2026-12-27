import Foundation

/// Earlier copies of the open tabs (GitHub #1341): one an hour of each row's
/// file, for a day, in "Session Copies" beside them. A session gone wrong
/// was written over the only copy there was. A copy is the row's own file,
/// put back by quitting Yab and copying it over the one it is named after.
/// Confined to Session.writes.
enum SessionCopies {
    static let every: TimeInterval = 3600
    static let kept: TimeInterval = 24 * 3600

    static func folder(for file: URL) -> URL {
        file.deletingLastPathComponent().appendingPathComponent("Session Copies", isDirectory: true)
    }

    /// Before `file` is written over: what it holds now, if its last copy is
    /// an hour old. A clone on APFS, so it takes no room until they differ.
    static func keep(_ file: URL, now: Date = Date()) {
        let manager = FileManager.default, folder = folder(for: file)
        guard manager.fileExists(atPath: file.path) else { return }
        let name = file.deletingPathExtension().lastPathComponent
        let all = ((try? manager.contentsOfDirectory(atPath: folder.path)) ?? []).compactMap { entry in
            taken(entry).map { (entry: entry, of: $0.name, at: $0.at) }
        }
        if let last = all.filter({ $0.of == name }).map(\.at).max(), now.timeIntervalSince(last) < every, last <= now { return }
        try? manager.createDirectory(at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        try? manager.copyItem(at: file, to: folder.appendingPathComponent("\(name).\(Int(now.timeIntervalSince1970)).json"))
        for old in all where now.timeIntervalSince(old.at) > kept {
            try? manager.removeItem(at: folder.appendingPathComponent(old.entry))
        }
    }

    /// The row a copy is of and when it was taken; nil for any other file,
    /// which is never touched.
    static func taken(_ entry: String) -> (name: String, at: Date)? {
        let parts = entry.split(separator: ".")
        guard parts.count == 3, parts[2] == "json", parts[0].hasPrefix("session"), let at = TimeInterval(parts[1]) else { return nil }
        return (String(parts[0]), Date(timeIntervalSince1970: at))
    }
}
