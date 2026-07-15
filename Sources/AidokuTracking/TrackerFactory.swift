//
//  TrackerFactory.swift
//  AidokuTracking
//

import AidokuDomain
import Foundation

/// Builds the default set of trackers with shared dependencies.
public enum TrackerFactory {
    public static func makeAllTrackers(
        network: any NetworkSession = URLSessionNetworkSession(),
        store: any KeyValueStore,
        trackStore: any TrackStore,
        auth: any ServerAuthProvider = EmptyServerAuthProvider(),
        reloginNotifier: any ReloginNotifier = NoOpReloginNotifier(),
        logger: any TrackingLogger = NoOpTrackingLogger()
    ) -> [any Tracker] {
        [
            KomgaTracker(network: network, auth: auth, trackStore: trackStore, logger: logger),
            KavitaTracker(network: network, auth: auth, trackStore: trackStore),
            SuwayomiTracker(network: network, auth: auth, trackStore: trackStore),
            AniListTracker(network: network, store: store, reloginNotifier: reloginNotifier),
            MyAnimeListTracker(network: network, store: store, reloginNotifier: reloginNotifier),
            MangaBakaTracker(network: network, store: store, reloginNotifier: reloginNotifier, logger: logger),
            ShikimoriTracker(network: network, store: store, reloginNotifier: reloginNotifier, logger: logger),
            BangumiTracker(network: network, store: store, reloginNotifier: reloginNotifier)
        ]
    }

    public static func makeService(
        network: any NetworkSession = URLSessionNetworkSession(),
        store: any KeyValueStore,
        trackStore: any TrackStore,
        history: any HistoryProvider = EmptyHistoryProvider(),
        auth: any ServerAuthProvider = EmptyServerAuthProvider(),
        settings: (any TrackingSettings)? = nil,
        reloginNotifier: any ReloginNotifier = NoOpReloginNotifier(),
        logger: any TrackingLogger = NoOpTrackingLogger(),
        eventBus: AppEventBus? = nil,
        pageTrackingState: PageTrackingState = PageTrackingState()
    ) -> TrackerService {
        let trackers = makeAllTrackers(
            network: network,
            store: store,
            trackStore: trackStore,
            auth: auth,
            reloginNotifier: reloginNotifier,
            logger: logger
        )
        return TrackerService(
            trackers: trackers,
            trackStore: trackStore,
            history: history,
            settings: settings ?? DefaultTrackingSettings(store: store),
            eventBus: eventBus,
            logger: logger,
            pageTrackingState: pageTrackingState
        )
    }

    /// Async convenience that preloads page-tracking state from the store.
    public static func makeServiceLoadingState(
        network: any NetworkSession = URLSessionNetworkSession(),
        store: any KeyValueStore,
        trackStore: any TrackStore,
        history: any HistoryProvider = EmptyHistoryProvider(),
        auth: any ServerAuthProvider = EmptyServerAuthProvider(),
        settings: (any TrackingSettings)? = nil,
        reloginNotifier: any ReloginNotifier = NoOpReloginNotifier(),
        logger: any TrackingLogger = NoOpTrackingLogger(),
        eventBus: AppEventBus? = nil
    ) async -> TrackerService {
        let state = await trackStore.loadPageTrackingState()
        let service = makeService(
            network: network,
            store: store,
            trackStore: trackStore,
            history: history,
            auth: auth,
            settings: settings,
            reloginNotifier: reloginNotifier,
            logger: logger,
            eventBus: eventBus,
            pageTrackingState: state
        )
        return service
    }
}
