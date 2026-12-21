import Foundation
#if canImport(FoundationModels)
import FoundationModels
#endif

nonisolated struct ChatLine: Codable, Sendable, Identifiable {
    var id: UUID { token }
    let role:String
    let content:String
    var label:String? = nil
    private var token = UUID()
    enum CodingKeys:String,CodingKey { case role,content }
    init(_ role:String,_ content:String,label:String?=nil) { self.role = role;self.content = content;self.label=label }
}

nonisolated struct CoachEndpoint: Sendable {
    let url:URL
    let model:String
    let secret:String

    init(address:String, model:String,secret:String) throws {
        let clean = address.trimmingCharacters(in:.whitespacesAndNewlines)
        guard let parts = URLComponents(string:clean),let host = parts.host,!host.isEmpty,
              parts.user == nil, parts.password == nil, parts.query == nil, parts.fragment == nil,
              !clean.contains("\\"),!clean.contains("%"),!clean.contains("@"),
              !clean.contains(where:\.isWhitespace), let url = parts.url,
              url.host?.lowercased() == host.lowercased(),
              url.scheme == "https" || (url.scheme == "http" && ["localhost","127.0.0.1"].contains(host)),
              (1...65535).contains(parts.port ?? 443), !parts.path.isEmpty else {
            throw CoachError("请填写完整 HTTPS 接口地址，不含凭据或查询参数。仅本机回环地址可以使用 HTTP。")
        }
        let name = model.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !name.isEmpty,name.count <= 150 else { throw CoachError("请填写模型名称。") }
        let key = secret.trimmingCharacters(in:.whitespacesAndNewlines)
        guard key.utf8.count <= 4096,key.utf8.allSatisfy({ $0 > 32 && $0 < 127 }) else { throw CoachError("请检查访问令牌格式。") }
        guard key.isEmpty || url.scheme == "https" else { throw CoachError("只允许通过 HTTPS 发送令牌。") }
        self.url = url;self.model = name;self.secret = key
    }

    private struct Request: Encodable {
        let model:String
        let messages:[ChatLine]
        let stream = false
        let temperature:Double
        let max_tokens = 512
    }
    private struct Reply: Decodable {
        struct Choice: Decodable {
            struct Message:Decodable { let content:String }
            let message:Message
        }
        let choices:[Choice]
    }

    func answer(_ messages:[ChatLine]) async throws -> String {
        var request = URLRequest(url:url,cachePolicy:.reloadIgnoringLocalCacheData,timeoutInterval:60)
        request.httpMethod = "POST"
        request.httpBody = try JSONEncoder().encode(Request(model:model,messages:messages,temperature:messages.first?.content == TechniqueNotes.instruction ? 0 : 0.25))
        request.setValue("application/json",forHTTPHeaderField:"Content-Type")
        if !secret.isEmpty { request.setValue("Bearer "+secret,forHTTPHeaderField:"Authorization") }
        let config = URLSessionConfiguration.ephemeral
        config.httpCookieStorage = nil
        config.urlCache = nil
        config.urlCredentialStorage = nil
        config.timeoutIntervalForResource = 90
        let session = URLSession(configuration:config,delegate:NoChatRedirect(),delegateQueue:nil)
        defer { session.invalidateAndCancel() }
        let (bytes,response) = try await session.bytes(for:request)
        guard let http = response as? HTTPURLResponse else { throw CoachError("模型接口未返回 HTTP 响应。") }
        guard (200...299).contains(http.statusCode) else { throw CoachError(Self.status(http.statusCode)) }
        var data = Data()
        for try await byte in bytes {
            if data.count >= 512*1024 { throw CoachError("返回内容过大，请缩短问题后重试。") }
            data.append(byte)
        }
        guard let result = try? JSONDecoder().decode(Reply.self,from:data),
              let value = result.choices.first?.message.content else { throw CoachError("无法读取回答，请核对 Chat Completions 接口。") }
        return try CoachModel.checked(value)
    }
    static func status(_ code:Int) -> String {
        switch code {
        case 301...399:return "接口返回重定向，已停止发送。请填写最终地址。"
        case 401,403:return "模型服务拒绝访问，请检查令牌和模型权限。"
        case 429:return "模型服务请求过多，请稍后重试。"
        default:return "模型服务异常（HTTP \(code)），请核对地址和模型名称。"
        }
    }
}

private nonisolated final class NoChatRedirect:NSObject,URLSessionTaskDelegate {
    func urlSession(_ session:URLSession,task:URLSessionTask,willPerformHTTPRedirection response:HTTPURLResponse,
                    newRequest request:URLRequest,completionHandler:@escaping @Sendable (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}

nonisolated struct CoachError: LocalizedError {
    let reason:String
    init(_ message:String) { reason = message }
    var errorDescription:String? { reason }
}

nonisolated enum CoachModel {
    static let instruction = "你是肌感的中文力量训练教练。只回答健身问题，肌感中的分化指把一轮训练分配给不同的训练日（如三分化推、拉、腿），频率是每周实际训练天数。两者独立配置，A/B 在练完整轮后切换。只讲训练安排与一般知识，不自行提供具体姿势口令，动作技术请用户打开动作资料核对。用简体中文纯文本，最多三条简短提示，不使用 Markdown。区分已知信息和建议。不编造成绩、测量结果或来源，不声称看到了用户、摄像头或健康数据。不诊断、不解读检验结果、不推荐极限重量、药物或带痛训练。提到疼痛时优先提示暂停并寻求专业评估。你不能操作设备或更改计划。"
    static func messages(question:String,reference:String,context:String,history:[ChatLine]) -> [ChatLine] {
        let extra = [reference,context].filter { !$0.isEmpty }.joined(separator:"\n")
        return [ChatLine("system",instruction)] + history.suffix(4).map { ChatLine($0.role,String($0.content.prefix(600))) }
            + [ChatLine("user",extra.isEmpty ? question : extra+"\n问题\n"+question)]
    }
    static func checked(_ response:String) throws -> String {
        let value = response.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !value.isEmpty else { throw CoachError("模型没有返回可显示的文字。请换一个问法。") }
        return String(value.prefix(6000))
    }

    static var unavailable:String? {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, macOS 26.0, *) {
            let model = SystemLanguageModel.default
            switch model.availability {
            case .available:
                return model.supportsLocale(Locale(identifier:"zh_CN")) ? nil : "系统模型暂不支持简体中文。"
            case .unavailable(.deviceNotEligible): return "这台设备不支持 Apple 智能。"
            case .unavailable(.appleIntelligenceNotEnabled): return "请在系统设置中开启 Apple 智能。"
            case .unavailable(.modelNotReady): return "系统语言模型还在准备，请稍后重试。"
            default:return "此设备暂时无法使用系统语言模型。"
            }
        }
        #endif
        return "端侧语言模型需要 iOS 26 或更新版本。"
    }

    static func local(_ messages:[ChatLine]) async throws -> String {
        if let unavailable { throw CoachError(unavailable) }
        #if canImport(FoundationModels)
        if #available(iOS 26.0, macOS 26.0, *) {
            let conversation = messages.dropFirst().map { line in
                (line.role == "user" ? "用户\n" : "教练\n")+line.content
            }.joined(separator:"\n")
            let session = LanguageModelSession(instructions:messages.first?.content ?? instruction)
            let response = try await session.respond(to:conversation,options:GenerationOptions(maximumResponseTokens:512))
            return try checked(response.content)
        }
        #endif
        throw CoachError("端侧模型无法使用。")
    }
}

/// Technique answers are extractive. Never render the raw model text as a movement cue.
nonisolated struct TechniqueNotes:Sendable {
    let title:String
    let lines:[String]
    static let instruction = "你是力量训练资料检索员。根据最后的问题，在给定的动作资料中选择最有帮助的原文条目。只输出1至3个相关条目的编号，用英文逗号分隔。不要改写原文，不要解释。如果资料不能回答就输出0。"
    static func applies(_ question:String) -> Bool {
        let schedule = ["分化","安排","训练计划","排期","先练","每周","休息日","顺序","训练周期","组间休息","几天","一周"]
        let form = ["发力","姿势","错误","纠正","步骤","怎么做","怎么练","下放","角度"]
        if schedule.contains(where:question.contains) && !form.contains(where:question.contains) { return false }
        let topics = ["发力","怎么做","怎么练","动作","姿势","姿态","步骤","错误","口令","纠正","注意","脚","蹲","挺","手腕","膝","肘","肩","背部","腰","颈","髋","胸","支撑","弯举","呼吸","角度","下放","蹬","卧推","划船","硬拉","抬","推起","下沉","握","form","technique"]
        return topics.contains { question.localizedCaseInsensitiveContains($0) }
    }
    func request(_ question:String) -> [ChatLine] {
        let excerpt = lines.enumerated().map { "\($0.offset+1). \($0.element)" }.joined(separator:"\n")
        return [ChatLine("system",Self.instruction),ChatLine("user","动作："+title+"\n"+excerpt+"\n问题："+question+"\n只输出编号。")]
    }
    func answer(_ raw:String,question:String) -> ChatLine {
        let text = raw.trimmingCharacters(in:.whitespacesAndNewlines).replacingOccurrences(of:"，",with:",")
        let parts = text.components(separatedBy:",").map { $0.trimmingCharacters(in:.whitespacesAndNewlines) }
        let picks = parts.compactMap { Int($0) }
        guard !lines.isEmpty, (1...3).contains(parts.count), picks.count == parts.count,
              picks.allSatisfy({ (1...lines.count).contains($0) }) else {
            return ChatLine("assistant","未能从现有资料中核对回答。可以换一个问法或查看所选动作的 3D 示范。",label:"未找到可引用的要点")
        }
        var ids = Set(picks)
        if question.contains("发力") { ids.insert(1) }
        if question.contains("错误") { ids.insert(lines.count) }
        let body = ids.sorted().map { "• "+lines[$0-1] }.joined(separator:"\n\n")
        return ChatLine("assistant",title+"\n\n"+body,label:"模型选取 · 动作库原文")
    }
}
