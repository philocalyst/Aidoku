//
//  NullAdaptersTests.swift
//  AidokuPlatformTests
//

import AidokuPlatform
import XCTest

final class NullAdaptersTests: XCTestCase {
    func testPlatformServicesNullBundle() async throws {
        let services = PlatformServices.null()
        let authorized = await services.notifications.isAuthorized()
        XCTAssertTrue(authorized)

        let files = try await services.filePicker.openFiles()
        XCTAssertTrue(files.isEmpty)

        let opened = await services.openURL.open(URL(string: "https://example.com")!)
        XCTAssertFalse(opened)

        let revealed = await services.revealFile.reveal(fileAt: URL(fileURLWithPath: "/tmp"))
        XCTAssertFalse(revealed)
    }

    func testNullNotificationsPost() async throws {
        let service = NullNotificationService()
        let note = ChapterNotification.newChapters(
            sourceId: "local",
            mangaId: "m1",
            mangaTitle: "Test Manga",
            chapterCount: 2
        )
        try await service.post(note)
        let posted = await service.posted
        XCTAssertEqual(posted.count, 1)
        XCTAssertEqual(posted[0].title, "Test Manga")
        XCTAssertTrue(posted[0].body.contains("2"))
    }

    func testNullNotificationsDenied() async {
        let service = NullNotificationService(authorizationGranted: false, autoGrantAuthorization: false)
        do {
            try await service.post(
                ChapterNotification(identifier: "1", title: "t", body: "b")
            )
            XCTFail("Expected authorizationDenied")
        } catch let error as PlatformError {
            XCTAssertEqual(error, .authorizationDenied)
        } catch {
            XCTFail("Unexpected error \(error)")
        }
    }

    func testNullOAuthSession() async throws {
        let callback = URL(string: "aidoku://auth?code=abc")!
        let session = NullOAuthSession(callbackURL: callback)
        let result = try await session.start(
            url: URL(string: "https://example.com/oauth")!,
            callbackScheme: "aidoku"
        )
        XCTAssertEqual(result, callback)
    }

    func testNullChallengeWebView() async throws {
        let expected = ChallengeWebViewResult(
            finalURL: URL(string: "https://example.com/"),
            cookies: [ChallengeCookie(name: "cf", value: "1", domain: "example.com")]
        )
        let host = NullChallengeWebView(result: expected)
        let result = try await host.presentChallenge(
            request: ChallengeWebViewRequest(urlRequest: URLRequest(url: URL(string: "https://example.com")!)),
            isComplete: { _ in true }
        )
        XCTAssertEqual(result.cookies.count, 1)
        XCTAssertEqual(result.cookies[0].name, "cf")
    }

    func testWindowsToastBackendRecords() async throws {
        let toast = NullWindowsToastBackend()
        let service = WindowsNotificationService(toast: toast)
        try await service.post(
            ChapterNotification(identifier: "id1", title: "Title", body: "Body")
        )
        let toasts = await toast.toasts
        XCTAssertEqual(toasts.count, 1)
        XCTAssertEqual(toasts[0].title, "Title")
    }

    func testChapterNotificationIdentifiable() {
        let note = ChapterNotification(identifier: "x", title: "t", body: "b")
        XCTAssertEqual(note.id, "x")
    }
}
