import SwiftUI

struct ModelPicker: View {
    @Environment(ExerciseLibrary.self) private var library

    var body: some View {
        @Bindable var library = library
        Picker("模型", selection: $library.model) {
            ForEach(BodyModel.allCases) { model in
                Text(model.label).tag(model)
            }
        }
        .pickerStyle(.segmented)
        .frame(width: 106)
        .accessibilityIdentifier("modelPicker")
    }
}

struct BodyAtlasView: View {
    @Environment(ExerciseLibrary.self) private var library
    @State private var selected: Muscle?
    @State private var revealing = false
    @State private var showIndex = false
    @State private var showCredits = false
    @State private var resetID = 0
    @State private var startFromBack = false

    var body: some View {
        GeometryReader { bounds in
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        ModelPicker()
                        Spacer()
                        Button { showIndex = true } label: {
                            Label("肌肉列表", systemImage: "list.bullet")
                                .font(.subheadline.weight(.medium)).frame(minHeight: 44)
                        }
                        .accessibilityIdentifier("muscleIndex")
                    }
                    MuscleAtlas(selected: selected, reveal: revealing, startFromBack: startFromBack) { id in
                        revealing = false
                        selected = library.muscles.first { $0.id == id }
                    }
                    .id(resetID)
                    .frame(height: min(600, max(330, bounds.size.height - 260)))
                    if let selected {
                        selection(selected)
                    } else {
                        Text("想了解哪块肌肉？").font(.title3.bold())
                        Text("轻点模型查看名称和相关动作。双指缩放，左右滑动旋转，放大后可上下移动。")
                            .font(.subheadline).foregroundStyle(Color.muted).lineSpacing(4)
                    }
                }
                .padding(.horizontal, 20).padding(.bottom, 20)
                .frame(maxWidth: 680).frame(maxWidth: .infinity)
            }
        }
        .navigationTitle("肌肉图谱")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showCredits = true } label: { Image(systemName: "info.circle") }
                    .accessibilityLabel("素材与授权")
            }
        }
        .sheet(isPresented: $showCredits) { CreditsView() }
        .sheet(isPresented: $showIndex) {
            MuscleIndex { muscle in
                selected = muscle
                revealing = true
                // Stay in this orientation when the user taps another muscle nearby.
                switch muscle.id {
                case 3...8, 13...16, 28...41, 51...52, 57...59, 73...86, 90...99, 109:
                    startFromBack = true
                default: startFromBack = false
                }
                resetID += 1
            }
        }
    }

    @ViewBuilder
    private func selection(_ muscle: Muscle) -> some View {
        let related = library.exercises.filter { $0.involves(muscle.id) }
        HStack {
            Circle().fill(Color.muscle).frame(width: 10, height: 10)
            Text(muscle.name).font(.title3.bold()).accessibilityIdentifier("muscleName")
            if revealing {
                Text("透视").font(.caption).foregroundStyle(Color.muted)
            }
            Spacer()
            Button("清除") { selected = nil; revealing = false }
                .font(.subheadline).foregroundStyle(Color.muted)
        }
        if related.isEmpty {
            Text("动作库暂未收录这块肌肉的训练动作。")
                .font(.subheadline).foregroundStyle(Color.muted)
        } else {
            ForEach(related) { exercise in
                NavigationLink {
                    ExerciseDetail(exercise: exercise)
                } label: {
                    HStack(spacing: 12) {
                        exercise.preview(for: library.model)
                            .resizable().scaledToFit().frame(width: 52, height: 52)
                            .background(Color.paper).clipShape(RoundedRectangle(cornerRadius: 10))
                        VStack(alignment: .leading, spacing: 4) {
                            Text(exercise.name).font(.headline)
                            Text(exercise.primaryIds.contains(muscle.id) ? "主要发力" : "辅助发力")
                                .font(.subheadline).foregroundStyle(Color.muted)
                        }
                        Spacer()
                        Image(systemName: "chevron.right").font(.footnote).foregroundStyle(Color.muted)
                    }
                    .contentShape(Rectangle())
                }
                .accessibilityIdentifier("related-" + exercise.id)
            }
        }
    }
}

private struct MuscleIndex: View {
    @Environment(ExerciseLibrary.self) private var library
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    let select: (Muscle) -> Void

    var body: some View {
        let keyword = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let muscles = library.muscles.filter { muscle in
            keyword.isEmpty || muscle.name.localizedStandardContains(keyword) ||
            library.exercises.contains {
                $0.involves(muscle.id) && ($0.region.contains(keyword) || $0.name.contains(keyword) ||
                    ($0.primaryIds.contains(muscle.id) ? $0.muscle : $0.secondary).contains(keyword))
            }
        }
        NavigationStack {
            List(muscles) { muscle in
                Button {
                    select(muscle)
                    dismiss()
                } label: {
                    HStack {
                        Text(muscle.name)
                        Spacer()
                        let count = library.exercises.filter { $0.involves(muscle.id) }.count
                        if count > 0 {
                            Text("\(count) 个动作").foregroundStyle(Color.muted).font(.subheadline)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .accessibilityIdentifier("muscle-" + muscle.key)
            }
            .listStyle(.plain)
            .overlay { if muscles.isEmpty { ContentUnavailableView.search(text: query) } }
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always),
                        prompt: "搜索肌肉或动作")
            .navigationTitle("肌肉列表")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("取消") { dismiss() } }
        }
    }
}
