import SwiftUI

@main
struct MothAndTideApp: App {
    var body: some Scene {
        WindowGroup {
            ZStack {
                Color(red: 12 / 255, green: 25 / 255, blue: 37 / 255)
                    .ignoresSafeArea()
                GameWebView()
            }
            .preferredColorScheme(.dark)
        }
    }
}
