import SwiftUI

@main
struct MuscleSenseApp: App {
    @State private var library = ExerciseLibrary()

    @State private var coach = CoachStore()
    @State private var bodyData = BodyStore()
    @State private var videos = RecordingLibrary()

    var body: some Scene {
        WindowGroup {
            CoachTabs()
                .tint(Color.muscle)
                .environment(library)
                .environment(coach)
                .environment(bodyData)
                .environment(videos)
                .task { await videos.loadIfNeeded() }
                .environment(\.locale, Locale(identifier: "zh_CN"))
        }
    }
}

extension Color {
    static let ink = Color(red: 0.098, green: 0.106, blue: 0.125)
    static let muted = Color(red: 0.392, green: 0.420, blue: 0.463)
    static let paper = Color(red: 0.957, green: 0.961, blue: 0.969)
    static let muscle = Color(red: 0.953, green: 0.329, blue: 0.145)
}
