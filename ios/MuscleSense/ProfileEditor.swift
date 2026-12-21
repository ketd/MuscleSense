import SwiftUI

struct ProfileEditor: View {
    @Environment(ExerciseLibrary.self) private var library
    @Environment(CoachStore.self) private var coach
    @Environment(\.dismiss) private var dismiss
    @State var profile: TrainingProfile
    private var equipment: [String] {
        Set(library.exercises.flatMap(\.equipmentNames)).subtracting(["徒手"]).sorted()
    }
    private var reminderTime: Binding<Date> {
        Binding(get:{ Civil.calendar.date(bySettingHour:profile.hour,minute:profile.minute,second:0,of:.now) ?? .now },
                set:{ date in
                    profile.hour = Civil.calendar.component(.hour,from:date)
                    profile.minute = Civil.calendar.component(.minute,from:date)
                })
    }
    var body: some View {
        NavigationStack {
            Form {
                identity
                Section("训练偏好") {
                    Picker("训练目标",selection:$profile.goal) { ForEach(TrainingProfile.goals,id:\.self) { Text($0) } }
                    Picker("训练经验",selection:$profile.level) { ForEach(["入门","进阶","熟练"],id:\.self) { Text($0) } }
                    Picker("常用场地",selection:$profile.location) { ForEach(["健身房","居家","户外","其他"],id:\.self) { Text($0) } }
                    Picker("单次时长",selection:$profile.minutes) {
                        ForEach(TrainingProfile.durations,id:\.self) { n in Text("\(n) 分钟").tag(n) }
                    }
                    VStack(alignment:.leading,spacing:10) {
                        Text("固定每周可训练日")
                        WeekSelection(days:$profile.availableDays)
                    }.padding(.vertical,6)
                }
                selection
                Section {
                    Toggle("训练日提醒",isOn:$profile.remind)
                    if profile.remind { DatePicker("提醒时间",selection:reminderTime,displayedComponents:.hourAndMinute) }
                } footer: { Text("按当前计划和本地时间安排未来 30 天的提醒，每次打开应用时更新。") }

            }
            .navigationTitle("训练档案").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement:.cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement:.confirmationAction) {
                    Button("保存") { if coach.saveProfile(profile) { dismiss() } }.disabled(profile.infoError != nil).accessibilityIdentifier("saveProfile")
                }
            }
        }.storageStatus(coach)
    }

    private func optional(_ key: WritableKeyPath<TrainingProfile,String?>) -> Binding<String> {
        Binding(get:{profile[keyPath:key] ?? ""},set:{profile[keyPath:key] = $0.isEmpty ? nil : $0})
    }

    private func amount(_ label:String,_ placeholder:String,_ value:Binding<String>,suffix:String) -> some View {
        HStack {
            Text(label)
            Spacer()
            TextField(placeholder,text:value).keyboardType(.decimalPad).multilineTextAlignment(.trailing)
                .accessibilityLabel(label).accessibilityIdentifier("profile-"+label)
            Text(suffix).foregroundStyle(Color.muted)
        }
    }

    @ViewBuilder private var identity: some View {
        Section {
            TextField("昵称",text:$profile.nickname)
            Picker("性别",selection:$profile.gender) { ForEach(["不填写","男","女","其他"],id:\.self) { Text($0) } }
            Toggle("使用出生日期",isOn:Binding(get:{ profile.birthday != nil },set:{ value in
                if value {
                    let years = Int(profile.age).flatMap { (1...120).contains($0) ? $0 : nil } ?? 25
                    profile.birthday = BodyDate.string(BodyDate.calendar.date(byAdding:.year,value: -years,to:.now)!)
                } else { profile.birthday = nil }
            }))
            if let birth = profile.birthday {
                DatePicker("出生日期",selection:Binding(get:{ BodyDate.date(birth) ?? .now },
                    set:{ profile.birthday = BodyDate.string($0) }),in:BodyDate.date("1900-01-01")! ... Date.now,displayedComponents:.date)
            } else {
                HStack { Text("年龄"); TextField("选填",text:$profile.age).keyboardType(.numberPad).multilineTextAlignment(.trailing); Text("岁").foregroundStyle(Color.muted) }
            }
            amount("身高","选填",$profile.height,suffix:"cm")
            amount("档案体重","选填",$profile.weight,suffix:"kg")
        } header: { Text("个人资料 · 选填") }
        footer: { Text("性别和 3D 模型分别设置。档案体重仅为参考，记录变化请到「身体数据」添加测量。") }
        Section {
            amount("目标体重","选填",optional(\.goalWeight),suffix:"kg")
            amount("目标体脂率","选填",optional(\.goalFat),suffix:"%")
            amount("活动系数 PAL","1.0 – 3.0",optional(\.activity),suffix:"")
            TextField("个人注意事项，仅作备忘",text:$profile.restrictions,axis:.vertical).lineLimit(1...4)
            if let issue = profile.infoError { Text(issue).font(.footnote).foregroundStyle(.red) }
        } header: { Text("身体目标 · 选填") }
        footer: { Text("活动系数用于估算每日总消耗，不确定可以留空。历史测量如需估算静息代谢，请填写出生日期。") }
    }

    private var selection: some View {
        Section {
            NavigationLink {
                List {
                    ForEach(Array(Set(library.exercises.map(\.region))).sorted(),id:\.self) { region in
                        CheckRow(label:region,value:region,selected:$profile.regions)
                    }
                }.navigationTitle("重点部位")
            } label: { LabeledContent("重点部位",value:profile.regions.isEmpty ? "不限" : profile.regions.sorted().joined(separator:"、")) }
            NavigationLink { FocusPicker(focus:$profile.focus) } label: {
                LabeledContent("3D 选择肌群",value:"\(profile.focus.count) 项")
            }
            Toggle("仅用指定器械和徒手",isOn:$profile.limited)
            if profile.limited {
                NavigationLink {
                    List(equipment,id:\.self) { name in
                        CheckRow(label:name,value:name,selected:$profile.equipment)
                    }.navigationTitle("可用器械")
                } label: { LabeledContent("可用器械",value:profile.equipment.isEmpty ? "仅徒手" : "\(profile.equipment.count) 种") }
            }
            NavigationLink {
                List(library.exercises) { item in
                    CheckRow(label:item.name,value:item.id,selected:$profile.excluded)
                }.navigationTitle("排除动作")
            } label: { LabeledContent("排除动作",value:"\(profile.excluded.count) 个") }
        } header: { Text("动作筛选") }
        footer: { Text("新计划会优先选重点肌群的动作。部位与器械需要单独选择。保存偏好会保留原有计划，可在计划中重新生成。") }
    }
}

private struct CheckRow<T: Hashable>: View {
    let label: String
    let value: T
    @Binding var selected: Set<T>
    var body: some View {
        Button {
            if !selected.insert(value).inserted { selected.remove(value) }
        } label: {
            HStack {
                Text(label).foregroundStyle(Color.ink)
                Spacer()
                if selected.contains(value) { Image(systemName:"checkmark") }
            }.contentShape(Rectangle())
        }.accessibilityAddTraits(selected.contains(value) ? .isSelected : [])
    }
}

struct FocusPicker: View {
    @Environment(ExerciseLibrary.self) private var library
    @Binding var focus: Set<Int>
    @State private var selected: Muscle?
    var body: some View {
        List {
            Section {
                HStack { ModelPicker(); Spacer(); Text("轻点肌肉查看").font(.subheadline) }
                MuscleAtlas(selected:selected,reveal:true,onPick:pick).frame(height:320)
                if let chosen = selected {
                    CheckRow(label:chosen.name,value:chosen.id,selected:$focus)
                    let count = library.exercises.filter { $0.primaryIds.contains(chosen.id) }.count
                    Text("主练动作 \(count) 个").font(.caption).foregroundStyle(Color.muted)
                }
            }
            Section("有主练动作的肌群") {
                ForEach(library.muscles.filter { muscle in library.exercises.contains { $0.primaryIds.contains(muscle.id) } }) { muscle in
                    CheckRow(label:muscle.name,value:muscle.id,selected:$focus)
                }
            }
        }.navigationTitle("重点肌群").navigationBarTitleDisplayMode(.inline)
    }
    private func pick(_ id:Int?) { selected = library.muscles.first { $0.id == id } }
}

struct MovementPicker: View {
    @Environment(CoachStore.self) private var coach
    @Environment(ExerciseLibrary.self) private var library
    @Environment(\.dismiss) private var dismiss
    var excluding: String?
    let choose: (Exercise) -> Void
    @State private var search = ""
    @State private var selected: Muscle?
    @State private var atlas = false
    @State private var region = "全部"
    private var results: [Exercise] {
        library.results(query:search,region:region == "全部" ? nil : region).filter { e in
            guard e.id != excluding, coach.profile.allows(e) else { return false }
            return selected.map { e.involves($0.id) } ?? true
        }
    }
    var body: some View {
        NavigationStack {
            List {
                HStack {
                    Picker("部位",selection:$region) {
                        ForEach(["全部"] + Array(Set(library.exercises.map(\.region))).sorted(),id:\.self) { Text($0) }
                    }.labelsHidden()
                    Spacer()
                    Button(atlas ? "收起图谱" : "3D 选肌肉",systemImage:"cube") { atlas.toggle() }.buttonStyle(.borderless)
                }
                if atlas {
                    MuscleAtlas(selected:selected,reveal:true) { id in selected = library.muscles.first { $0.id == id } }
                        .frame(height:295)
                }
                if let selected {
                    Button("取消筛选 · "+selected.name) { self.selected = nil }
                }
                if results.isEmpty {
                    Text("没有匹配的动作，请检查档案中的可用器械、排除动作和当前筛选。").foregroundStyle(Color.muted)
                }
                ForEach(results) { e in
                    Button {
                        choose(e); dismiss()
                    } label: {
                        HStack(spacing:12) {
                            e.preview(for:library.model).resizable().scaledToFit().frame(width:60,height:60)
                            VStack(alignment:.leading,spacing:5) {
                                Text(e.name).font(.headline).foregroundStyle(Color.ink)
                                Text(e.muscle+" · "+e.equipment).font(.caption).foregroundStyle(Color.muted)
                            }
                        }
                    }.accessibilityIdentifier("pickMove-"+e.id)
                }
            }.searchable(text:$search,prompt:"动作、肌肉或器械")
                .navigationTitle("选择动作").navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement:.cancellationAction) { Button("取消") { dismiss() } } }
        }
    }
}
