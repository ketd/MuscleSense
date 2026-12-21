import Foundation
import AVFoundation
import Observation

/// Owns only the app's training clips. There is no link from this store to chat,
/// health data, photo-library exports, cloud storage or analytics.
@Observable @MainActor final class RecordingLibrary {
    private(set) var entries:[RecordingEntry] = []
    private(set) var current:RecordingEntry?
    private(set) var lastSaved:UUID?
    private(set) var problem:String?
    private let root:URL
    private var loaded=false
    private let fm=FileManager.default

    #if os(iOS)
    private let writeOptions:Data.WritingOptions = [.atomic,.completeFileProtectionUnlessOpen]
    #else
    private let writeOptions:Data.WritingOptions = [.atomic]
    #endif

    init(folder:URL? = nil) {
        var name="TrainingVideos"
        #if DEBUG
        let args=ProcessInfo.processInfo.arguments
        if args.contains("-isolatedCoach") { name="UITestVideos" }
        #endif
        root = folder ?? FileManager.default.urls(for:.applicationSupportDirectory,in:.userDomainMask)[0].appending(path:name)
        #if DEBUG
        if folder == nil && name == "UITestVideos" && args.contains("-resetCoach") {
            try? fm.removeItem(at:root)
        }
        #endif
    }
    private func ensureFolder() throws {
        try fm.createDirectory(at:root,withIntermediateDirectories:true)
        var flags=URLResourceValues()
        flags.isExcludedFromBackup=true
        var dir=root
        try dir.setResourceValues(flags)
        #if os(iOS)
        try fm.setAttributes([.protectionKey:FileProtectionType.completeUnlessOpen],ofItemAtPath:root.path)
        #endif
    }
    func movie(_ id:UUID) -> URL { root.appending(path:id.uuidString+".mov") }
    private func index(_ id:UUID) -> URL { root.appending(path:id.uuidString+".json") }
    private func size(_ id:UUID) -> Int64 {
        (try? movie(id).resourceValues(forKeys:[.fileSizeKey]).fileSize).map { Int64($0) } ?? 0
    }
    private func persist(_ item:RecordingEntry) throws {
        try JSONEncoder().encode(item).write(to:index(item.id),options:writeOptions)
    }
    private func insert(_ item:RecordingEntry) {
        entries.removeAll { $0.id==item.id }
        entries.append(item)
        entries.sort { $0.created > $1.created }
    }
    func loadIfNeeded() async {
        if loaded { return }
        do {
            try ensureFolder()
            let videos = try fm.contentsOfDirectory(at:root,includingPropertiesForKeys:nil).filter { $0.pathExtension=="mov" }
            loaded = true
            // Sidecars left before any frames were captured may contain movement labels.
            for path in try fm.contentsOfDirectory(at:root,includingPropertiesForKeys:nil) where path.pathExtension == "json" {
                guard let id=UUID(uuidString:path.deletingPathExtension().lastPathComponent),id != current?.id,
                      !fm.fileExists(atPath:movie(id).path) else { continue }
                try? fm.removeItem(at:path)
            }
            for url in videos {
                guard let id=UUID(uuidString:url.deletingPathExtension().lastPathComponent), id != current?.id else { continue }
                let data = try? Data(contentsOf:index(id))
                let decoded = data.flatMap { try? JSONDecoder().decode(RecordingEntry.self,from:$0) }
                if let item=decoded,item.id==id,item.duration>0 {
                    insert(item);continue
                }
                // A crash or interruption may have finalized the movie before its sidecar.
                // Keep the clip visible and deletable even if its container is incomplete.
                var entry = decoded.flatMap { $0.id == id ? $0 : nil } ??
                    RecordingEntry(id:id,created:Date.distantPast,day:"日期未知",sessionID:nil,marks:[])
                let duration=(try? await AVURLAsset(url:url).load(.duration).seconds) ?? 0
                guard fm.fileExists(atPath:url.path), current?.id != id else { continue }
                entry.finish(seconds:duration,size:size(id),detail:duration > 0 ? "上次录制中断，已找回可播放部分。" : "这段录像未能正常结束，可能无法播放。")
                insert(entry)
                if entry.duration>0, decoded?.id == id { try? persist(entry) }
            }
        } catch { problem="无法打开本机录像目录。请解锁设备并检查剩余空间。" }
    }
    func begin(exerciseID:String,name:String,sessionID:UUID?) throws -> RecordingEntry {
        guard current == nil else { throw RecordingFailure("已有一段录像正在录制或保存。") }
        try ensureFolder()
        let date=Date()
        var entry=RecordingEntry(id:UUID(),created:date,day:BodyDate.string(date),sessionID:sessionID,marks:[])
        entry.append(.exercise,at:0,id:exerciseID,name:name)
        try persist(entry)
        current=entry
        lastSaved=nil;problem=nil
        return entry
    }
    @discardableResult
    func mark(id:UUID,kind:RecordingMark.Kind,at time:Double,exerciseID:String,name:String,message:String="") -> Bool {
        guard var item=current,item.id==id, time.isFinite,time>=0 else { return false }
        if kind == .exercise && item.exercises.last?.exerciseID==exerciseID { return false }
        if kind != .exercise && item.exercises.last?.exerciseID != exerciseID { return false }
        item.append(kind,at:time,id:exerciseID,name:name,message:message)
        current=item
        do { try persist(item) } catch { problem="时间标记暂时保留在内存，请尽快结束录制并检查存储空间。" }
        return true
    }
    func finish(_ id:UUID,url:URL?,duration:Double,reason:String?) {
        guard var item=current,item.id==id else { return }
        defer { current=nil }
        let bytes = size(id)
        guard let url, url.standardizedFileURL==movie(id).standardizedFileURL,bytes>0,
              duration.isFinite,duration>0 else {
            problem=reason ?? "未得到可播放视频。请检查相机和存储空间。"
            if bytes==0 {
                try? fm.removeItem(at:index(id))
                try? fm.removeItem(at:movie(id))
            } else {
                item.finish(seconds:0,size:bytes,detail:problem)
                insert(item)
            }
            return
        }
        item.finish(seconds:duration,size:bytes,detail:reason)
        insert(item)
        lastSaved=id
        do {
            try persist(item)
            #if os(iOS)
            try fm.setAttributes([.protectionKey:FileProtectionType.complete],ofItemAtPath:url.path)
            #endif
            problem=reason
        } catch { problem="视频已保留，时间标记或文件保护未能完成。请检查存储空间。" }
    }
    func remove(_ id:UUID) throws {
        guard current?.id != id else { throw RecordingFailure("请先结束录制。") }
        if fm.fileExists(atPath:movie(id).path) { try fm.removeItem(at:movie(id)) }
        entries.removeAll { $0.id==id }
        if lastSaved==id { lastSaved=nil }
        if fm.fileExists(atPath:index(id).path) { try fm.removeItem(at:index(id)) }
    }
    func clearNotice() { problem=nil }
}
nonisolated struct RecordingFailure:LocalizedError {
    let reason:String
    init(_ text:String) { reason=text }
    var errorDescription:String? { reason }
}
