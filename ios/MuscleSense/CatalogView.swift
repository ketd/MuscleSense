import SwiftUI

struct CatalogView: View {
    @Environment(ExerciseLibrary.self) private var library
    @State private var search = ""
    @State private var region: String?
    @State private var equipment: String?
    @State private var pickingEquipment = false
    @FocusState private var editing: Bool

    private var matches: [Exercise] {
        library.results(query: search, region: region, equipment: equipment)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 9) {
                Image("brand_mark").resizable().frame(width: 32, height: 32).accessibilityHidden(true)
                Text("肌感").font(.system(size: 25, weight: .bold)).fixedSize().accessibilityAddTraits(.isHeader)
                Spacer()
                NavigationLink {
                    GearCatalog()
                } label: {
                    ViewThatFits(in: .horizontal) {
                        Label("器械库", systemImage: "dumbbell").fixedSize()
                        Text("器械库").fixedSize()
                        Image(systemName: "dumbbell")
                    }
                    .font(.subheadline.weight(.medium))
                    .frame(minWidth: 44, minHeight: 44)
                }
                .accessibilityIdentifier("openGear")
                .accessibilityLabel("器械库")
                NavigationLink {
                    BodyAtlasView()
                } label: {
                    ViewThatFits(in: .horizontal) {
                        Label("肌肉图谱", systemImage: "cube").fixedSize()
                        Text("肌肉图谱").fixedSize()
                        Image(systemName: "cube")
                    }
                    .font(.subheadline.weight(.medium))
                    .frame(minWidth: 44, minHeight: 44)
                }
                .accessibilityIdentifier("openAtlas")
                .accessibilityLabel("肌肉图谱")
                NavigationLink {
                    ExerciseRows(items: library.exercises.filter { library.saved.contains($0.id) }, favorites: true)
                        .navigationTitle("我的收藏")
                        .navigationBarTitleDisplayMode(.inline)
                } label: {
                    Image(systemName: "bookmark").font(.headline)
                        .frame(width: 44, height: 44)
                }
                .accessibilityIdentifier("saved")
                .accessibilityLabel("我的收藏")
            }
            .frame(minHeight: 68)
            .padding(.leading, 20)
            .padding(.trailing, 8)

            HStack(spacing: 10) {
                searchField
                Button {
                    editing = false
                    pickingEquipment = true
                } label: {
                    Label("筛选", systemImage: "slider.horizontal.3")
                        .font(.subheadline.weight(.medium))
                        .fixedSize()
                        .padding(.horizontal, 13)
                        .frame(minHeight: 46)
                        .foregroundStyle(equipment == nil ? Color.ink : .white)
                        .background(equipment == nil ? Color.paper : Color.ink, in: RoundedRectangle(cornerRadius: 14))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("equipmentPicker")
                .accessibilityValue(equipment ?? "全部器械")
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 4)

            ViewThatFits(in: .horizontal) {
                tabs
                ScrollView(.horizontal) { tabs }.scrollIndicators(.hidden)
            }
            if let equipment {
                HStack {
                    Button {
                        self.equipment = nil
                    } label: {
                        HStack(spacing: 7) {
                            Text(equipment).font(.subheadline.weight(.medium))
                            Image(systemName: "xmark.circle.fill").font(.footnote)
                        }
                        .foregroundStyle(Color(red: 0.65, green: 0.22, blue: 0.06))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Color.muscle.opacity(0.10), in: Capsule())
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("清除器械筛选，" + equipment)
                    .accessibilityIdentifier("clearEquipment")
                    Spacer()
                    Text("\(matches.count) 个动作")
                        .font(.subheadline.monospacedDigit())
                        .foregroundStyle(Color.muted)
                        .accessibilityIdentifier("matchCount")
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 2)
            }
            Divider().opacity(0.55)
            if library.exercises.isEmpty {
                ContentUnavailableView("动作资料加载失败", systemImage: "exclamationmark.triangle")
            } else {
                ExerciseRows(items: matches)
                    .id([region ?? "", search, equipment ?? ""])
            }
        }
        .frame(maxWidth: 720)
        .foregroundStyle(Color.ink)
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $pickingEquipment) {
            EquipmentPicker(items: library.results(query: search, region: region), selected: $equipment)
                .presentationDragIndicator(.visible)
        }
    }

    private var searchField: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass").foregroundStyle(Color.muted)
            TextField("搜索动作、肌肉或器械", text: $search)
                .focused($editing)
                .submitLabel(.search)
                .accessibilityIdentifier("search")
                .autocorrectionDisabled()
            if !search.isEmpty {
                Button { search = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(Color.muted).frame(width: 44, height: 44)
                }
                .accessibilityLabel("清空搜索")
            }
        }
        .font(.subheadline)
        .tint(Color.muscle)
        .padding(.leading, 14)
        .frame(minHeight: 46)
        .background(Color.paper, in: RoundedRectangle(cornerRadius: 14))
    }

    private var tabs: some View {
        let names = library.exercises.map(\.region)
        let options = ["全部"] + names.indices.compactMap { index in
            names.firstIndex(of: names[index]) == index ? names[index] : nil
        }
        return HStack(spacing: 0) {
            ForEach(options, id: \.self) { option in
                let selected = (region ?? "全部") == option
                Button {
                    editing = false
                    region = option == "全部" ? nil : option
                } label: {
                    Text(option)
                        .font(.subheadline.weight(selected ? .bold : .regular))
                        .foregroundStyle(selected ? Color.ink : Color.muted)
                        .fixedSize()
                        .frame(minWidth: 44, maxWidth: .infinity, minHeight: 50)
                        .contentShape(Rectangle())
                        .overlay(alignment: .bottom) {
                            if selected { Capsule().fill(Color.muscle).frame(width: 24, height: 3) }
                        }
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(.horizontal, 10)
    }
}

private struct ExerciseRows: View {
    @Environment(ExerciseLibrary.self) private var library
    let items: [Exercise]
    var favorites = false

    var body: some View {
        if items.isEmpty {
            ContentUnavailableView(
                favorites ? "还没有收藏的动作" : "没有找到匹配的动作",
                systemImage: favorites ? "bookmark" : "magnifyingglass",
                description: Text(favorites ? "点击动作右侧的书签即可收藏" : "换个关键词、部位或器械试试")
            )
        } else {
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(items) { item in
                        HStack(spacing: 0) {
                            NavigationLink {
                                ExerciseDetail(exercise: item)
                            } label: {
                                HStack(spacing: 16) {
                                    item.preview(for: library.model)
                                        .resizable().scaledToFit()
                                        .frame(width: 84, height: 84)
                                        .background(Color.paper)
                                        .clipShape(RoundedRectangle(cornerRadius: 16))
                                        .accessibilityHidden(true)
                                    VStack(alignment: .leading, spacing: 5) {
                                        Text(item.name).font(.headline)
                                        Text("\(item.muscle) · \(item.equipment)")
                                            .font(.subheadline).foregroundStyle(Color.muted)
                                        Text(item.cue).font(.footnote)
                                            .foregroundStyle(Color(red: 0.263, green: 0.286, blue: 0.333))
                                    }
                                    .multilineTextAlignment(.leading)
                                    .fixedSize(horizontal: false, vertical: true)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.vertical, 14)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("exercise-\(item.id)")
                            BookmarkButton(exercise: item)
                        }
                        .padding(.leading, 20)
                        .padding(.trailing, 8)
                        Divider().padding(.horizontal, 20).opacity(0.5)
                    }
                }
                .frame(maxWidth: 720)
                .frame(maxWidth: .infinity)
            }
            .scrollDismissesKeyboard(.interactively)
            .foregroundStyle(Color.ink)
        }
    }
}

struct BookmarkButton: View {
    @Environment(ExerciseLibrary.self) private var library
    let exercise: Exercise

    var body: some View {
        let saved = library.saved.contains(exercise.id)
        Button {
            library.toggle(exercise.id)
        } label: {
            Image(systemName: saved ? "bookmark.fill" : "bookmark")
                .font(.system(size: 20))
                .foregroundStyle(saved ? Color.muscle : Color.muted)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel((saved ? "取消收藏" : "收藏") + exercise.name)
        .accessibilityIdentifier("bookmark-\(exercise.id)")
    }
}

private struct EquipmentPicker: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var type
    let items: [Exercise]
    @Binding var selected: String?

    var body: some View {
        let counts = items.reduce(into: [String: Int]()) { counts, item in
            for name in Set(item.equipmentNames) { counts[name, default: 0] += 1 }
        }
        let names = counts.keys.sorted { left, right in
            let a = counts[left, default: 0], b = counts[right, default: 0]
            return a == b ? left.localizedStandardCompare(right) == .orderedAscending : a > b
        }
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    option(nil, count: items.count)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: type.isAccessibilitySize ? 290 : 148), spacing: 12)], spacing: 12) {
                        ForEach(names, id: \.self) { name in
                            option(name, count: counts[name, default: 0])
                        }
                    }
                    if items.isEmpty {
                        Text("没有匹配的动作，试试更改搜索词或训练部位。")
                            .font(.subheadline).foregroundStyle(Color.muted).padding(.top, 8)
                    }
                }
                .padding(20)
            }
            .navigationTitle("选择器械")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
            }
        }
    }

    private func option(_ name: String?, count: Int) -> some View {
        let current = name == selected
        let label = name ?? "全部器械"
        return Button {
            selected = current ? nil : name
            dismiss()
        } label: {
            HStack(spacing: 6) {
                Text(label).font(.subheadline.weight(.medium))
                Spacer(minLength: 0)
                Text("\(count)").font(.subheadline.monospacedDigit())
                    .foregroundStyle(current ? .white : Color.muted)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .frame(minHeight: 52)
            .foregroundStyle(current ? .white : Color.ink)
            .background(current ? Color.ink : Color.paper, in: RoundedRectangle(cornerRadius: 14))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityValue("\(count) 个动作")
        .accessibilityIdentifier("equipment-" + label)
        .accessibilityAddTraits(current ? .isSelected : [])
    }
}

extension Exercise {
    private static let previews: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.totalCostLimit = 16 * 1024 * 1024
        return cache
    }()

    func preview(for model: BodyModel) -> Image {
        let key = "preview-" + motionName(for: model)
        if let cached = Self.previews.object(forKey: key as NSString) {
            return Image(uiImage: cached)
        }
        guard let url = Bundle.main.url(forResource: key, withExtension: "png", subdirectory: "content"),
              let image = UIImage(contentsOfFile: url.path)
        else { return Image(thumbnail(for: model)) }
        let cost = (image.cgImage?.bytesPerRow ?? 0) * (image.cgImage?.height ?? 0)
        Self.previews.setObject(image, forKey: key as NSString, cost: cost)
        return Image(uiImage: image)
    }
}
