//
//  ErrorView.swift
//  AidokuAppUI
//

import AidokuDomain
import SwiftCrossUI

public struct ErrorView: View {
    public var message: String
    public var retry: (@MainActor @Sendable () async -> Void)?

    @Environment(\.aidokuTheme) private var theme
    @State private var loading = false

    public init(message: String, retry: (@MainActor @Sendable () async -> Void)? = nil) {
        self.message = message
        self.retry = retry
    }

    public init(error: Error, retry: (@MainActor @Sendable () async -> Void)? = nil) {
        if let aidoku = error as? AidokuError {
            switch aidoku {
            case .notFound: self.message = "Not found"
            case .cancelled: self.message = "Cancelled"
            case .invalidData(let detail): self.message = "Invalid data: \(detail)"
            case .io(let detail): self.message = "I/O error: \(detail)"
            case .network(let detail): self.message = "Network error: \(detail)"
            case .source(let detail): self.message = detail
            case .persistence(let detail): self.message = "Storage error: \(detail)"
            case .unauthorized: self.message = "Unauthorized"
            case .unsupported(let detail): self.message = "Unsupported: \(detail)"
            }
        } else {
            self.message = error.localizedDescription
        }
        self.retry = retry
    }

    public var body: some View {
        VStack(spacing: 10) {
            Text("⚠")
                .font(.title)
                .foregroundColor(theme.secondaryLabel)

            Text(message)
                .font(theme.bodyFont)
                .foregroundColor(theme.secondaryLabel)
                .multilineTextAlignment(.center)

            if let retry {
                if loading {
                    ProgressView()
                } else {
                    Button("Retry") {
                        Task { @MainActor in
                            loading = true
                            await retry()
                            loading = false
                        }
                    }
                }
            }
        }
        .padding(theme.contentPadding)
        .frame(maxWidth: .infinity)
    }
}
