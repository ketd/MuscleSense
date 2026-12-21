import SwiftUI

extension Gear {
    private static let images: NSCache<NSString, UIImage> = {
        let store = NSCache<NSString, UIImage>()
        store.totalCostLimit = 22 * 1024 * 1024
        return store
    }()

    var preview: Image {
        let key = asset as NSString
        if let cached = Self.images.object(forKey: key) { return Image(uiImage: cached) }
        guard let file = Bundle.main.url(forResource: asset, withExtension: "png", subdirectory: "content"),
              let image = UIImage(contentsOfFile: file.path) else { return Image(systemName: "dumbbell") }
        let cost = (image.cgImage?.bytesPerRow ?? 0) * (image.cgImage?.height ?? 0)
        Self.images.setObject(image, forKey: key, cost: cost)
        return Image(uiImage: image)
    }
}

struct GearCatalog: View {
    @Environment(ExerciseLibrary.self) private var library
    @Environment(\.dynamicTypeSize) private var type
    @State private var query = ""
    @State private var category = "全部"
    @State private var tutorials = false
    @FocusState private var editing: Bool

    private var categories: [String] {
        library.gear.reduce(into: ["全部"]) { list, item in
            if !list.contains(item.category) { list.append(item.category) }
        }
    }

    private var matches: [Gear] {
        library.gear.filter {
            (category == "全部" || $0.category == category)
            && (!tutorials || !$0.exercises.isEmpty)
            && $0.matches(query)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            search
            categoriesBar
            let options = matches
            HStack {
                Text("\(options.count) 件器械")
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(Color.muted)
                    .accessibilityIdentifier("gearCount")
                Spacer()
                Button {
                    editing = false
                    tutorials.toggle()
                } label: {
                    Label("只看有教程", systemImage: tutorials ? "checkmark.circle.fill" : "circle")
                        .labelStyle(.titleAndIcon)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(tutorials ? Color.muscle : Color.muted)
                        .frame(minHeight: 44)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("gearHasLessons")
                .accessibilityAddTraits(tutorials ? .isSelected : [])
            }
            .padding(.horizontal, 18)
            if options.isEmpty {
                ContentUnavailableView {
                    Label("没有匹配的器械", systemImage: "magnifyingglass")
                } description: {
                    Text("换个器械名称或肌肉名称试试")
                } actions: {
                    Button("清除筛选") {
                        editing = false
                        query = ""
                        category = "全部"
                        tutorials = false
                    }
                }
            } else {
                ScrollView {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: type.isAccessibilitySize ? 292 : 138),
                                                 spacing: 14, alignment: .top)], spacing: 20) {
                        ForEach(options) { item in
                            NavigationLink {
                                GearDetail(station: item)
                            } label: {
                                GearTile(station: item)
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier(item.asset)
                            .accessibilityLabel(item.name)
                            .accessibilityValue(item.exercises.isEmpty ? "器械图解" : "\(item.exercises.count) 个动作")
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.bottom, 28)
                }
                .id([category, query, String(tutorials)])
                .scrollDismissesKeyboard(.immediately)
            }
        }
        .frame(maxWidth: 760)
        .foregroundStyle(Color.ink)
        .navigationTitle("器械库")
        .navigationBarTitleDisplayMode(.inline)
        .onDisappear { editing = false }
    }

    private var search: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass").foregroundStyle(Color.muted)
            TextField("搜索器械、别名或肌肉", text: $query)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .focused($editing)
                .submitLabel(.search)
                .accessibilityIdentifier("gearSearch")
            if !query.isEmpty {
                Button { query = "" } label: {
                    Image(systemName: "xmark.circle.fill").frame(width: 44, height: 44)
                }
                .foregroundStyle(Color.muted)
                .accessibilityLabel("清空搜索")
            }
        }
        .font(.subheadline)
        .tint(Color.muscle)
        .padding(.leading, 14)
        .frame(minHeight: 46)
        .background(Color.paper, in: RoundedRectangle(cornerRadius: 14))
        .padding(.horizontal, 18).padding(.vertical, 9)
    }

    private var categoriesBar: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(categories, id: \.self) { value in
                        let active = category == value
                        Button {
                            editing = false
                            category = value
                        } label: {
                            Text(value).font(.subheadline.weight(.medium))
                                .foregroundStyle(active ? .white : Color.ink)
                                .padding(.horizontal, 15)
                                .frame(minHeight: 35)
                                .background(active ? Color.ink : Color.paper, in: Capsule())
                                .frame(minHeight: 44)
                                .contentShape(Rectangle())
                        }
                        .id(value)
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("gearCategory-" + value)
                        .accessibilityAddTraits(active ? .isSelected : [])
                    }
                }
                .padding(.horizontal, 18)
            }
            .scrollIndicators(.hidden)
            .onChange(of: category) { _, value in
                withAnimation(.snappy) { proxy.scrollTo(value) }
            }
        }
    }
}

private struct GearTile: View {
    let station: Gear
    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            station.preview.resizable().scaledToFit()
                .background(Color.paper)
                .clipShape(RoundedRectangle(cornerRadius: 16))
                .accessibilityHidden(true)
                .padding(.bottom, 5)
            Text(station.name)
                .font(.headline)
                .fixedSize(horizontal: false, vertical: true)
            Text(station.muscles)
                .font(.footnote).foregroundStyle(Color.muted)
                .lineLimit(2)
            if station.exercises.isEmpty {
                Label("器械图解", systemImage: "cube")
                    .font(.caption).foregroundStyle(Color.muted)
            } else {
                Label("\(station.exercises.count) 个动作", systemImage: "play.circle.fill")
                    .font(.caption.bold()).foregroundStyle(Color(red: 0.78, green: 0.24, blue: 0.06))
            }
        }
        .multilineTextAlignment(.leading)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }
}

struct GearDetail: View {
    let station: Gear
    @Environment(ExerciseLibrary.self) private var library
    @State private var view = DemoPlayback()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                MotionPlayer(name: station.asset, playback: $view, inspection: true)
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "figure.strengthtraining.traditional")
                        .foregroundStyle(Color.muscle)
                    Text(station.muscles).font(.subheadline.weight(.semibold))
                }
                .padding(.vertical, 15)
                VStack(alignment: .leading, spacing: 7) {
                    Label("使用前调节", systemImage: "slider.horizontal.3")
                        .font(.subheadline.bold())
                        .foregroundStyle(Color(red: 0.67, green: 0.21, blue: 0.055))
                    Text(station.setup).lineSpacing(4)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(15)
                .background(Color(red: 1, green: 0.945, blue: 0.918), in: RoundedRectangle(cornerRadius: 16))

                let items = library.lessons(for: station)
                Text(items.isEmpty ? "使用要点" : "动作教程")
                    .font(.headline).accessibilityAddTraits(.isHeader).padding(.top, 21).padding(.bottom, 8)
                Text(station.tip).lineSpacing(4).padding(.bottom, 7)
                ForEach(items) { item in
                    HStack(spacing: 0) {
                        NavigationLink {
                            ExerciseDetail(exercise: item, showEquipmentLinks: false)
                        } label: {
                            HStack(spacing: 13) {
                                item.preview(for: library.model).resizable().scaledToFit()
                                    .frame(width: 68, height: 68)
                                    .clipShape(RoundedRectangle(cornerRadius: 12))
                                    .accessibilityHidden(true)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(item.name).font(.headline)
                                    Text(item.muscle).font(.subheadline).foregroundStyle(Color.muted)
                                }
                                .multilineTextAlignment(.leading)
                                Spacer()
                                Image(systemName: "play.circle.fill").font(.title3).foregroundStyle(Color.muscle)
                            }
                            .contentShape(Rectangle())
                            .padding(.vertical, 8)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("gearLesson-" + item.id)
                        BookmarkButton(exercise: item)
                    }
                }

                Divider().padding(.vertical, 14)
                VStack(alignment: .leading, spacing: 7) {
                    if !station.aliases.isEmpty {
                        Text(station.aliases.joined(separator: " · ")).fixedSize(horizontal: false, vertical: true)
                    }
                    if station.sizeMm.count == 3 {
                        Text("模型尺寸（宽 × 深 × 高）  " + station.sizeMm.map { String($0) }.joined(separator: " × ") + " mm")
                    }
                }
                .font(.footnote)
                .foregroundStyle(Color.muted)
                Link(destination: station.source) {
                    Label("参考资料", systemImage: "arrow.up.right")
                        .font(.subheadline.weight(.medium))
                        .frame(minHeight: 44)
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 8).padding(.bottom, 26)
            .frame(maxWidth: 620).frame(maxWidth: .infinity)
        }
        .foregroundStyle(Color.ink)
        .navigationTitle(station.name)
        .navigationBarTitleDisplayMode(.inline)
    }
}
