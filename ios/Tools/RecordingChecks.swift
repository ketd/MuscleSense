// From ios/ on macOS:
// xcrun swiftc -swift-version 6 MuscleSense/{BodyData,RecordingJournal,RecordingLibrary}.swift Tools/RecordingChecks.swift -o /tmp/check-videos && /tmp/check-videos
import Foundation

@main struct RecordingChecks {
    @MainActor static func main() async throws {
        var gate=CueGate()
        precondition(!gate.push("A",framing:false,at:0))
        precondition(!gate.push(nil,framing:false,at:0.1))
        precondition(!gate.push("A",framing:false,at:0.4))
        precondition(!gate.push("A",framing:false,at:0.55))
        precondition(gate.push("A",framing:false,at:0.81))
        precondition(!gate.push("A",framing:false,at:0.91))
        precondition(!gate.push("A",framing:false,at:0.81))
        precondition(!gate.push("A",framing:false,at:1.05))
        precondition(!gate.push("B",framing:true,at:2.00))
        precondition(!gate.push("B",framing:true,at:2.60))
        precondition(!gate.push("B",framing:true,at:3.20))
        precondition(gate.push("B",framing:true,at:3.86))
        precondition(!gate.push("C",framing:true,at:5.00))
        precondition(!gate.push("C",framing:true,at:9.00))
        precondition(recordingClock(7261)=="2:01:01")
        let temp=FileManager.default.temporaryDirectory.appending(path:UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:temp) }
        let session=UUID()
        let repo=RecordingLibrary(folder:temp)
        let a=try repo.begin(exerciseID:"squat",name:"深蹲",sessionID:session)
        let url=repo.movie(a.id)
        do { _=try repo.begin(exerciseID:"squat",name:"深蹲",sessionID:nil);preconditionFailure() } catch {}
        do { try repo.remove(a.id);preconditionFailure() } catch {}
        let payload=Data("stand-in".utf8)
        try payload.write(to:url)
        precondition(!repo.mark(id:UUID(),kind:.set,at:1,exerciseID:"squat",name:"深蹲"))
        precondition(!repo.mark(id:a.id,kind:.set,at:1,exerciseID:"other",name:"俯卧撑"))
        precondition(repo.mark(id:a.id,kind:.set,at:2,exerciseID:"squat",name:"深蹲"))
        precondition(repo.mark(id:a.id,kind:.correction,at:5,exerciseID:"squat",name:"深蹲",message:"纠正"))
        precondition(repo.mark(id:a.id,kind:.exercise,at:30,exerciseID:"other",name:"俯卧撑"))
        precondition(!repo.mark(id:a.id,kind:.exercise,at:33,exerciseID:"other",name:"俯卧撑"))
        precondition(repo.mark(id:a.id,kind:.set,at:35,exerciseID:"other",name:"俯卧撑"))
        precondition(repo.mark(id:a.id,kind:.set,at:9999,exerciseID:"other",name:"俯卧撑"))
        repo.finish(a.id,url:url,duration:3601,reason:nil)
        repo.finish(a.id,url:nil,duration:0,reason:"duplicated callback")
        let copy=RecordingLibrary(folder:temp)
        await copy.loadIfNeeded()
        precondition(copy.entries.count==1)
        let row=copy.entries[0]
        precondition(row.sessionID==session && row.issues==1 && row.sets==2 && row.duration==3601)
        precondition(row.active(at:29)?.exerciseID=="squat" && row.active(at:30)?.exerciseID=="other")
        precondition(row.marks.map(\.time)==[0,2,5,30,35])
        let failure=try copy.begin(exerciseID:"squat",name:"深蹲",sessionID:nil)
        copy.finish(failure.id,url:nil,duration:0,reason:"denied")
        precondition(copy.current == nil && copy.problem=="denied")
        try copy.remove(a.id)
        precondition(!FileManager.default.fileExists(atPath:url.path))
        precondition(copy.entries.isEmpty)
        let leftover=try FileManager.default.contentsOfDirectory(atPath:temp.path)
        precondition(leftover.isEmpty)
        print("Recording journal OK · debounce, time, chapters, disk, relaunch, duplicate callbacks, failed start and private deletion")
    }
}
