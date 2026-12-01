import SwiftUI
import SwiftData

#if canImport(UIKit)
import UIKit
#endif
#if os(iOS)
import GoogleMobileAds
#endif

@main
struct HabitTrackerApp: App {
    @State private var containerProvider = ModelContainerProvider.shared
    let store = HabitStore.shared
    @State private var showingStoreError = false
    @Environment(\.scenePhase) private var scenePhase

    init() {
        #if DEBUG
        // Set demo defaults before @AppStorage reads them so no dialogs appear.
        if CommandLine.arguments.contains("-marketingDemo") {
            UserDefaults.standard.set(true, forKey: "hasCompletedOnboarding")
        }
        #endif
        Analytics.start()
        SyncMonitor.shared.start()
        PurchaseManager.shared.start()
        #if os(iOS)
        // Buyers of Remove Ads never load the ads SDK at all (faster launch, no ad network traffic).
        if !PurchaseManager.shared.isAdFree {
            #if DEBUG
            MobileAds.shared.requestConfiguration.testDeviceIdentifiers = [
                "7898b85d170daffccea1430f55291c02",
                "eca025c65f76a343b5651fde452346bd", // Mac (simulator/Catalyst)
            ]
            #endif
            // Start SDK as early as possible so banner can load after a short delay (see AdMobBannerView).
            MobileAds.shared.start(completionHandler: { (_: InitializationStatus) in })
        }
        #endif
    }

    
    var body: some Scene {
        WindowGroup {
            MainTabView()
                .environment(containerProvider)
                .onAppear {
                    showingStoreError = containerProvider.storeLoadError != nil
                    Analytics.trackLaunchTimeOnce()
                    // Let the first frame render, then do housekeeping.
                    Task { @MainActor in
                        await Task.yield()
                        #if DEBUG
                        MarketingDemoSeeder.seedIfNeeded(store: store)
                        #endif
                        store.performLaunchMaintenance()
                    }
                }
                .onChange(of: scenePhase, initial: true) { _, phase in
                    guard phase == .active else { return }
                    store.processPendingWidgetToggles()
                    Analytics.sendDailySummaryIfNeeded(
                        habits: store.fetchHabits(),
                        cloudSyncOn: containerProvider.isCloudSyncEnabled
                    )
                    #if DEBUG
                    let isDemoMode = MarketingDemoSeeder.isActive
                    #else
                    let isDemoMode = false
                    #endif
                    let pm = PurchaseManager.shared
                    if !isDemoMode && pm.removeAdsProduct == nil && !pm.isAdFree {
                        Task { await pm.loadProduct() }
                    }
                }
                .alert("Your habits couldn't be opened", isPresented: $showingStoreError) {
                    Button("OK", role: .cancel) {}
                } message: {
                    Text("Your data hasn't been deleted, but changes you make now won't be saved. Please quit and reopen the app. If this keeps happening, contact support.\n\n\(containerProvider.storeLoadError ?? "")")
                }
        }
        .modelContainer(containerProvider.currentContainer)
        
        #if os(macOS)
        Settings {
            SettingsView()
        }
        #endif
    }
}
