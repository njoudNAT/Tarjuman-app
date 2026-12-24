import SwiftUI
import SwiftData

@main
struct MyApp: App {
    init() {
        // التطبيق عربي دايمًا مهما كانت لغة الجهاز
        UserDefaults.standard.set(["ar"], forKey: "AppleLanguages")
        UIView.appearance().semanticContentAttribute = .forceRightToLeft
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(\.locale, Locale(identifier: "ar"))
                .environment(\.layoutDirection, .rightToLeft)
        }
        .modelContainer(for: FavoriteItem.self)
    }
}
