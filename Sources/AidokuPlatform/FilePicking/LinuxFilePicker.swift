//
//  LinuxFilePicker.swift
//  AidokuPlatform
//
//  Optional zenity / kdialog-backed file picker for Linux desktop.
//

import Foundation

/// Linux desktop file picker using `zenity` or `kdialog` when present on `PATH`.
///
/// Falls back to ``PlatformError/unavailable`` when no dialog backend is found.
public actor LinuxFilePicker: FilePickingService {
    public enum Backend: String, Sendable {
        case auto
        case zenity
        case kdialog
    }

    public let backend: Backend

    public init(backend: Backend = .auto) {
        self.backend = backend
    }

    public func openFiles(options: FileOpenOptions) async throws -> [PickedFile] {
#if os(Linux)
        let resolved = try resolveBackend()
        switch resolved {
        case .zenity:
            return try await openWithZenity(options: options)
        case .kdialog:
            return try await openWithKDialog(options: options)
        case .auto:
            throw PlatformError.unavailable("No Linux file dialog backend")
        }
#else
        throw PlatformError.unsupported("LinuxFilePicker is only functional on Linux")
#endif
    }

    public func saveFile(options: FileSaveOptions, data: Data?) async throws -> URL? {
#if os(Linux)
        let resolved = try resolveBackend()
        let url: URL?
        switch resolved {
        case .zenity:
            url = try await saveWithZenity(options: options)
        case .kdialog:
            url = try await saveWithKDialog(options: options)
        case .auto:
            throw PlatformError.unavailable("No Linux file dialog backend")
        }
        if let url, let data {
            try data.write(to: url, options: .atomic)
        }
        return url
#else
        throw PlatformError.unsupported("LinuxFilePicker is only functional on Linux")
#endif
    }

#if os(Linux)
    private func resolveBackend() throws -> Backend {
        switch backend {
        case .zenity where isExecutableOnPath("zenity"):
            return .zenity
        case .kdialog where isExecutableOnPath("kdialog"):
            return .kdialog
        case .auto:
            if isExecutableOnPath("zenity") { return .zenity }
            if isExecutableOnPath("kdialog") { return .kdialog }
            throw PlatformError.unavailable("Install zenity or kdialog for file picking")
        case .zenity:
            throw PlatformError.unavailable("zenity not found on PATH")
        case .kdialog:
            throw PlatformError.unavailable("kdialog not found on PATH")
        }
    }

    private func isExecutableOnPath(_ name: String) -> Bool {
        let path = ProcessInfo.processInfo.environment["PATH"] ?? "/usr/bin:/bin"
        for dir in path.split(separator: ":") {
            let candidate = URL(fileURLWithPath: String(dir)).appendingPathComponent(name)
            if FileManager.default.isExecutableFile(atPath: candidate.path) {
                return true
            }
        }
        return false
    }

    private func openWithZenity(options: FileOpenOptions) async throws -> [PickedFile] {
        var args = ["--file-selection"]
        if options.allowsMultipleSelection {
            args.append("--multiple")
            args.append("--separator=|")
        }
        if options.canChooseDirectories {
            args.append("--directory")
        }
        if let prompt = options.prompt {
            args.append("--title=\(prompt)")
        }
        for ext in options.allowedTypes.extensions {
            args.append("--file-filter=*.\(ext)")
        }
        let output = try await runProcess(launchPath: "zenity", arguments: args)
        guard !output.isEmpty else { return [] }
        let paths = options.allowsMultipleSelection ? output.split(separator: "|").map(String.init) : [output]
        return paths
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .map { PickedFile(url: URL(fileURLWithPath: $0), requiresSecurityScope: false) }
    }

    private func saveWithZenity(options: FileSaveOptions) async throws -> URL? {
        var args = ["--file-selection", "--save", "--confirm-overwrite"]
        args.append("--filename=\(options.suggestedName)")
        if let prompt = options.prompt {
            args.append("--title=\(prompt)")
        }
        let output = try await runProcess(launchPath: "zenity", arguments: args)
        let path = output.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !path.isEmpty else { return nil }
        return URL(fileURLWithPath: path)
    }

    private func openWithKDialog(options: FileOpenOptions) async throws -> [PickedFile] {
        var args = ["--getopenfilename"]
        if options.allowsMultipleSelection {
            args.append("--multiple")
            args.append("--separate-output")
        }
        if options.canChooseDirectories {
            args = ["--getexistingdirectory"]
        }
        if let prompt = options.prompt {
            args.append("--title")
            args.append(prompt)
        }
        let filter = options.allowedTypes.extensions.map { "*.\($0)" }.joined(separator: " ")
        if !filter.isEmpty, !options.canChooseDirectories {
            args.append(".")
            args.append(filter)
        }
        let output = try await runProcess(launchPath: "kdialog", arguments: args)
        guard !output.isEmpty else { return [] }
        let paths = output.split(whereSeparator: \.isNewline).map(String.init)
        return paths
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .map { PickedFile(url: URL(fileURLWithPath: $0), requiresSecurityScope: false) }
    }

    private func saveWithKDialog(options: FileSaveOptions) async throws -> URL? {
        var args = ["--getsavefilename", options.suggestedName]
        if let prompt = options.prompt {
            args.append("--title")
            args.append(prompt)
        }
        let output = try await runProcess(launchPath: "kdialog", arguments: args)
        let path = output.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !path.isEmpty else { return nil }
        return URL(fileURLWithPath: path)
    }

    private func runProcess(launchPath: String, arguments: [String]) async throws -> String {
        try await withCheckedThrowingContinuation { continuation in
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
            process.arguments = [launchPath] + arguments
            let pipe = Pipe()
            process.standardOutput = pipe
            process.standardError = Pipe()
            do {
                try process.run()
            } catch {
                continuation.resume(throwing: PlatformError.io(error.localizedDescription))
                return
            }
            process.terminationHandler = { proc in
                let data = pipe.fileHandleForReading.readDataToEndOfFile()
                let text = String(data: data, encoding: .utf8) ?? ""
                // zenity/kdialog exit 1 on cancel
                if proc.terminationStatus == 1 {
                    continuation.resume(returning: "")
                } else if proc.terminationStatus == 0 {
                    continuation.resume(returning: text)
                } else {
                    continuation.resume(throwing: PlatformError.io("\(launchPath) exited \(proc.terminationStatus)"))
                }
            }
        }
    }
#endif
}
