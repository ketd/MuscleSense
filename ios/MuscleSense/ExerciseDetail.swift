import SwiftUI

struct ExerciseDetail: View {
    @Environment(ExerciseLibrary.self) private var library
    let exercise: Exercise
    var showEquipmentLinks = true
    @State private var playback = DemoPlayback()
    @State private var showMotion = true
    @State private var showCredits = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 16) {
                    Picker("查看方式", selection: $showMotion) {
                        Text("3D 演示").tag(true)
                        Text("肌肉图谱").tag(false)
                    }
                    .pickerStyle(.segmented)
                    ModelPicker()
                }
                .padding(.bottom, 14)
                if showMotion {
                    MotionPlayer(name: exercise.motionName(for: library.model), playback: $playback)
                } else {
                    MuscleAtlas(exercise: exercise)
                        .frame(height: 302)
                }
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 22) { legend }
                    VStack(alignment: .leading, spacing: 8) { legend }
                }
                .padding(.vertical, 16)

                VStack(alignment: .leading, spacing: 6) {
                    Text("发力提示").font(.subheadline.bold())
                        .foregroundStyle(Color(red: 0.67, green: 0.21, blue: 0.055))
                    Text(exercise.cue).font(.headline).lineSpacing(4)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)
                .background(Color(red: 1, green: 0.945, blue: 0.918), in: RoundedRectangle(cornerRadius: 16))

                HStack(spacing:16) {
                    NavigationLink { AskCoach(initial:exercise.id) } label: {
                        Label("问私教",systemImage:"bubble.left.and.text.bubble.right")
                    }
                    NavigationLink { PoseCoach(initial:exercise.id) } label: {
                        Label("录制与纠正",systemImage:"viewfinder")
                    }.accessibilityIdentifier("checkTechnique")
                }.font(.subheadline.bold()).foregroundStyle(Color.muscle).padding(.top,16)
                HStack {
                    Text("动作步骤").font(.headline).accessibilityAddTraits(.isHeader)
                    Spacer()
                    Text(exercise.equipment).font(.subheadline).foregroundStyle(Color.muted)
                }
                .padding(.top, 22).padding(.bottom, 12)
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(exercise.steps.indices, id: \.self) { index in
                        HStack(alignment: .top, spacing: 12) {
                            Text("\(index + 1)").font(.subheadline.bold()).frame(width: 24, height: 24)
                                .background(Color.paper, in: Circle())
                            Text(exercise.steps[index]).lineSpacing(4)
                        }
                    }
                }
                Text("常见错误").font(.headline).accessibilityAddTraits(.isHeader)
                    .padding(.top, 22).padding(.bottom, 12)
                Text(exercise.mistake).lineSpacing(4)

                if showEquipmentLinks {
                    let gear = library.gear(for: exercise)
                    if !gear.isEmpty {
                        Text("相关器械").font(.headline).padding(.top, 22).padding(.bottom, 8)
                        ForEach(gear) { station in
                            NavigationLink {
                                GearDetail(station: station)
                            } label: {
                                HStack(spacing: 12) {
                                    station.preview.resizable().scaledToFit()
                                        .frame(width: 58, height: 58)
                                        .clipShape(RoundedRectangle(cornerRadius: 10))
                                    Text(station.name).font(.subheadline.bold())
                                    Spacer()
                                    Image(systemName: "chevron.right").font(.footnote).foregroundStyle(Color.muted)
                                }
                                .padding(.vertical, 4)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("linked-" + station.id)
                        }
                    }
                }
                Divider().padding(.top, 22).padding(.bottom, 6)
                Link(destination: exercise.source) {
                    HStack {
                        Text("参考来源  " + exercise.sourceName)
                        Image(systemName: "arrow.up.right")
                    }
                    .frame(minHeight: 44)
                }
                Button("3D 素材与授权") { showCredits = true }.frame(minHeight: 44)
            }
            .padding(.horizontal, 20).padding(.top, 8).padding(.bottom, 24)
            .frame(maxWidth: 620).frame(maxWidth: .infinity)
        }
        .navigationTitle(exercise.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .topBarTrailing) { BookmarkButton(exercise: exercise) } }
        .sheet(isPresented: $showCredits) { CreditsView() }
    }

    @ViewBuilder private var legend: some View {
        cue("主练", exercise.muscle, .muscle)
        if !exercise.secondaryIds.isEmpty, !exercise.secondary.isEmpty {
            cue("辅助", exercise.secondary, Color(red: 1, green: 0.65, blue: 0.14))
        }
    }

    private func cue(_ role: String, _ name: String, _ color: Color) -> some View {
        HStack(spacing: 5) {
            Circle().fill(color).frame(width: 10, height: 10)
            Text(role).font(.subheadline).foregroundStyle(Color.muted)
            Text(name).font(.subheadline.bold())
        }
        .fixedSize(horizontal: true, vertical: false)
        .accessibilityElement(children: .combine)
    }
}

struct CreditsView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("高亮表示训练关注的肌肉，无法反映个人实际发力强度。两种体型均为示意，女性版本由作者基于男性网格调整而来。动作与模型尚未经过专业审校。")
                    Text("人体图谱").font(.headline)
                    Text("[Fit Mit With](https://github.com/slfresh/fitmitwith-anatomy-atlas) 由 slfresh 基于 [Z-Anatomy](https://github.com/Z-Anatomy/Models-of-human-anatomy) 和 [BodyParts3D](https://dbarchive.biosciencedbc.jp/en/bodyparts3d/) 制作。肌感重新打包了网格，按肌肉着色，为头部、手掌和脚掌添加平滑外壳，隐藏部分辅助组织。")
                    Text("训练动画").font(.headline)
                    Text("部分动作与绑定取自 Robin Neubauer 的 [human-muscle-rig](https://github.com/robin38n/human-muscle-rig)，经姿态、落点和网格适配。器械按训练动作与人物姿势同步，画面由 Metal 实时绘制。图谱、缩略图与训练动画按 [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/) 共享。")
                    if let url = Bundle.main.url(forResource: "CREDITS", withExtension: "txt", subdirectory: "content"),
                       let credits = try? String(contentsOf: url, encoding: .utf8) {
                        DisclosureGroup("完整署名") {
                            Text(credits).font(.footnote).textSelection(.enabled).padding(.top)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .tint(.blue).padding(20).lineSpacing(5)
            }
            .navigationTitle("素材与授权").navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("完成") { dismiss() } }
        }
    }
}
