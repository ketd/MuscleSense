import SwiftUI

struct SessionRecap: View {
    @Environment(CoachStore.self) private var coach
    @Environment(\.dismiss) private var dismiss
    let session: TrainingSession
    let finish: Bool
    let save: (String) -> Bool
    @State private var notes: String

    init(session: TrainingSession, finish: Bool, save: @escaping (String) -> Bool) {
        self.session = session
        self.finish = finish
        self.save = save
        _notes = State(initialValue: session.notes)
    }

    var body: some View {
        NavigationStack {
            Form {
                if finish {
                    Section {
                        SessionMetrics(session: session)
                    } footer: {
                        if session.complete {
                            Text("已完成全部组。确认后可在训练日历回看。")
                        } else {
                            Text("还有 \(session.totalCount - session.completedCount) 组未完成。只统计已完成的组。")
                        }
                    }
                }
                Section("训练笔记") {
                    TextField("记录发力感受和下次想调整的地方", text: $notes, axis: .vertical)
                        .lineLimit(4...10).accessibilityIdentifier("sessionNotes")
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(finish ? "结束训练？" : "训练笔记")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("返回") { dismiss() } }
            }
            .safeAreaInset(edge: .bottom) {
                sessionPrimary(finish ? "结束并保存训练" : "保存笔记", "checkmark", id: "sessionConfirm") {
                    if save(notes.trimmingCharacters(in: .whitespacesAndNewlines)) { dismiss() }
                }
                .padding(.horizontal, 20).padding(.vertical, 10).frame(maxWidth: 650)
                .frame(maxWidth: .infinity).background(.bar)
            }
        }
        .storageStatus(coach)
        .tint(Color.muscle)
    }
}

private struct SessionMetrics: View {
    let session: TrainingSession

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            metric(trainingTime(session.elapsed), "训练时长")
            metric("\(session.completedCount)/\(session.totalCount)", "完成组数")
            metric(trainingNumber(session.volume), "容量 kg·次")
        }
        .padding(.vertical, 6)
    }

    private func metric(_ value: String, _ label: String) -> some View {
        VStack(spacing: 6) {
            Text(value).font(.title3.bold()).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
            Text(label).font(.caption).foregroundStyle(Color.muted)
        }
        .frame(maxWidth: .infinity).accessibilityElement(children: .combine)
    }
}

struct TrainingSessionDetail: View {
    @Environment(RecordingLibrary.self) private var videos
    @Environment(ExerciseLibrary.self) private var library
    let session: TrainingSession
    var justFinished = false

    private func name(_ id: String) -> String {
        library.exercises.first { $0.id == id }?.name ?? id
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 8) {
                    if justFinished {
                        Label("训练已保存", systemImage: "checkmark.circle.fill")
                            .font(.subheadline.bold()).foregroundStyle(Color.muscle)
                    }
                    Text(session.title).font(.title.bold())
                    Text(session.logLabel)
                        .font(.subheadline).foregroundStyle(Color.muted)
                }
                VStack(alignment: .leading, spacing: 12) {
                    SessionMetrics(session: session)
                    Divider()
                    Text("容量按已完成组的重量 × 次数合计，不计自重和计时动作。")
                        .font(.caption).foregroundStyle(Color.muted)
                }
                .padding(16).background(Color.paper, in: RoundedRectangle(cornerRadius: 18))
                ForEach(videos.entries.filter { $0.sessionID==session.id }) { clip in
                    NavigationLink { RecordingReview(id:clip.id) } label: {
                        HStack {
                            Label(clip.name,systemImage:"play.rectangle.fill")
                            Spacer()
                            Text(recordingClock(clip.duration)).font(.subheadline.monospacedDigit())
                        }.font(.headline).foregroundStyle(Color.muscle)
                    }
                }
                if !session.notes.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("训练笔记").font(.headline)
                        Text(session.notes).font(.callout).textSelection(.enabled)
                    }
                }
                ForEach(session.moves.filter { $0.completedCount > 0 }) { move in
                    movement(move)
                }
                if !session.originalMoves.isEmpty {
                    DisclosureGroup("查看训练开始时的计划") {
                        ForEach(session.originalMoves) { move in
                            HStack {
                                Text(name(move.exerciseID))
                                Spacer()
                                Text(move.dose).foregroundStyle(Color.muted)
                            }
                            .font(.subheadline).padding(.top, 10)
                        }
                    }
                    .font(.headline).tint(Color.muscle).padding(16)
                    .background(Color.paper, in: RoundedRectangle(cornerRadius: 16))
                }
            }
            .padding(20).frame(maxWidth: 650).frame(maxWidth: .infinity, alignment: .center)
        }
        .accessibilityIdentifier("sessionDetail")
        .foregroundStyle(Color.ink)
        .navigationTitle(justFinished ? "训练回顾" : "训练详情")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func movement(_ move: TrainingMove) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(name(move.exerciseID)).font(.headline)
                Spacer()
                Text("\(move.completedCount) 组").font(.subheadline).foregroundStyle(Color.muted)
            }
            ForEach(Array(move.sets.enumerated()), id: \.element.id) { index, set in
                if set.completed {
                    Divider()
                    HStack(spacing: 10) {
                        Text("\(index + 1)").fontWeight(.semibold)
                            .frame(width: 26, height: 26).background(Color.paper, in: Circle())
                        if set.kind != "常规" { Text(set.kind).font(.caption).foregroundStyle(Color.muted) }
                        if move.timed || set.weight == 0 {
                            Text(set.display(timed: move.timed))
                        } else {
                            Text("\(trainingNumber(set.weight)) kg × \(set.reps) 次")
                        }
                        Spacer(minLength: 4)
                        if let effort = set.effort {
                            Text(effort).font(.caption.weight(.medium)).foregroundStyle(Color.muted)
                        }
                    }
                    .font(.subheadline).monospacedDigit()
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }
}
