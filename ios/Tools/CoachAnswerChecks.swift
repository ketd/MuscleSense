// From ios/
// xcrun swiftc -swift-version 6 MuscleSense/CoachAnswer.swift Tools/CoachAnswerChecks.swift -o /tmp/coach-check && /tmp/coach-check
// Optional --loopback for the local server from tools/coach/start-mac.sh.
import Foundation

@main
struct CoachAnswerChecks {
    static func main() async throws {
        let loop = "http://127.0.0.1:18089/v1/chat/completions"
        for bad in ["http://example.org/v1", "http://localhost.example.org/ai","https://user:token@abc.org/api",
                    "https://example.org/api?token=1","https://x.io/path#e","http://127.0.0.1:65536/v1","file:///tmp/ai"] {
            precondition((try? CoachEndpoint(address:bad,model:"a",secret:"")) == nil)
        }
        precondition((try? CoachEndpoint(address:loop,model:"a",secret:"key")) == nil)
        precondition((try? CoachEndpoint(address:"https://demo.example.test/api",model:"test",secret:"line\nbreak")) == nil)
        precondition((try? CoachEndpoint(address:"https://demo.example.test/api",model:"test",secret:"session-only")) != nil)
        let history=(0..<6).map { ChatLine($0%2 == 0 ? "user":"assistant","message \($0)") }
        let payload=CoachModel.messages(question:"hello",reference:"exercise",context:"",history:history)
        precondition(payload.count==6 && payload[0].role == "system" && payload[1].content=="message 2")
        precondition(payload.last?.content == "exercise\n问题\nhello")
        precondition((try? CoachModel.checked("  ")) == nil)
        let data=try JSONEncoder().encode(payload)
        let raw=String(decoding:data,as:UTF8.self)
        precondition(!raw.contains("token") && !raw.contains("message 0"))
        let book=TechniqueNotes(title:"测试",lines:["条目一","条目二","条目三"])
        for value in ["1,不可信口令","0","5","-1","2,2,2,2","1,2.0",""] {
            precondition(book.answer(value,question:"发力").label=="未找到可引用的要点")
        }
        let verified=book.answer("2, 3",question:"发力")
        precondition(verified.content.contains("条目一") && verified.content.contains("条目三"))
        precondition(TechniqueNotes.applies("我的胸部怎么发力"))
        precondition(!TechniqueNotes.applies("今天的动作顺序怎么安排"))
        print("Coach checks OK · local exception, token isolation, payload scope, prior turns")
        if CommandLine.arguments.contains("--loopback") {
            let client=try CoachEndpoint(address:loop,model:"muscle-coach",secret:"")
            let messages=CoachModel.messages(question:"三分化和一周练三次是同一回事吗？",reference:"",context:"",history:[])
            let text=try await client.answer(messages)
            precondition(!text.isEmpty)
            print(text.prefix(500))
        }
    }
}
