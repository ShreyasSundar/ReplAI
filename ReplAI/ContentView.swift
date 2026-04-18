import SwiftUI
import SwiftData

struct ContentView: View {
    @Query private var profiles: [UserProfile]
    @State private var isOnboarded = false

    var body: some View {
        Group {
            if isOnboarded {
                mainTabView
            } else {
                ProfileSetupView(onComplete: {
                    isOnboarded = true
                })
            }
        }
        .onAppear {
            isOnboarded = profiles.first?.isOnboarded == true
        }
        .onChange(of: profiles) { _, newProfiles in
            isOnboarded = newProfiles.first?.isOnboarded == true
        }
    }

    private var mainTabView: some View {
        TabView {
            NavigationStack {
                ContactsView()
            }
            .tabItem { Label("Contacts", systemImage: "person.2") }

            NavigationStack {
                SettingsView()
            }
            .tabItem { Label("Settings", systemImage: "gear") }
        }
    }
}
