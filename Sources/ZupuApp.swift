import SwiftUI

@main
struct ZupuApp: App {
    @AppStorage("appearance") private var appearance = "system"

    var body: some Scene {
        WindowGroup {
            RootView()
                .preferredColorScheme(colorScheme)
                .tint(Theme.accent)
        }
    }

    private var colorScheme: ColorScheme? {
        switch appearance {
        case "light": return .light
        case "dark": return .dark
        default: return nil
        }
    }
}

enum Theme {
    static let accent = Color(red: 0.08, green: 0.55, blue: 0.25)
}

struct RootView: View {
    var body: some View {
        TabView {
            NavigationStack {
                HomeView()
            }
            .tabItem { Label("专区", systemImage: "sportscourt") }

            NavigationStack {
                MeView()
            }
            .tabItem { Label("我的", systemImage: "person.crop.circle") }
        }
    }
}
