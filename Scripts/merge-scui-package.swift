#!/usr/bin/env swift
// merge-scui-package.swift
//
// Scans Sources/ for SCUI monorepo modules and regenerates the marked sections
// of Package.swift. Safe for partial trees: only emits targets that exist on disk.
//
// Target platforms: iOS, macOS, Linux, Windows (via SPM / SwiftCrossUI backends).
// Android is OUT OF SCOPE — never emit AndroidBackend product deps.
//
// Usage:
//   swift Scripts/merge-scui-package.swift           # dry-run (print plan)
//   swift Scripts/merge-scui-package.swift --write   # rewrite Package.swift markers
//   swift Scripts/merge-scui-package.swift --check   # exit 1 if Package.swift is stale
//
// Does NOT remove or rewrite legacy Aidoku / AidokuApp / Aidoku (macOS) targets.

import Foundation

// MARK: - Platform policy

/// Supported SCUI host platforms. Android is intentionally excluded.
enum SCUIPlatformPolicy {
    static let supported = ["iOS", "macOS", "Linux", "Windows"]
    /// Product names that must never appear in generated Package.swift edges.
    static let forbiddenProducts: Set<String> = [
        "AndroidBackend",
        "Android",
    ]
    /// Package identities associated with Android backends (defensive).
    static let forbiddenPackageSubstrings: [String] = [
        "android",
    ]
}

// MARK: - Catalog

struct TargetSpec {
    var name: String
    var path: String
    var kind: Kind
    var internalDeps: [String]
    /// Internal deps that are only linked when *that* directory also exists.
    var optionalInternalDeps: [String]
    var externalProducts: [ExternalProduct]
    var product: ProductKind?
    var testPath: String?
    var swift6: Bool
    var comment: String

    enum Kind: String {
        case target
        case executableTarget
        case testTarget
    }

    enum ProductKind {
        case library
        case executable
    }

    struct ExternalProduct {
        var name: String
        var package: String
    }
}

/// Canonical SCUI graph. Order is topological-ish for readability.
/// Keep in sync with modules under Sources/ (except legacy Aidoku / AidokuExec / Aidoku_MacOS / AidokuTests).
let scuiCatalog: [TargetSpec] = [
    TargetSpec(
        name: "AidokuDomain",
        path: "Sources/AidokuDomain",
        kind: .target,
        internalDeps: [],
        optionalInternalDeps: [],
        externalProducts: [],
        product: .library,
        testPath: "Tests/AidokuDomainTests",
        swift6: true,
        comment: "Pure models, IDs, AppEventBus"
    ),
    TargetSpec(
        name: "AidokuNetworking",
        path: "Sources/AidokuNetworking",
        kind: .target,
        internalDeps: ["AidokuDomain"],
        optionalInternalDeps: [],
        externalProducts: [
            // CloudflareDetector HTML heuristics (already a monorepo dependency).
            TargetSpec.ExternalProduct(name: "SwiftSoup", package: "SwiftSoup"),
        ],
        product: .library,
        testPath: "Tests/AidokuNetworkingTests",
        swift6: true,
        comment: "URLSession stack / request helpers"
    ),
    TargetSpec(
        name: "AidokuPlatform",
        path: "Sources/AidokuPlatform",
        kind: .target,
        internalDeps: ["AidokuDomain"],
        optionalInternalDeps: [],
        externalProducts: [],
        product: .library,
        testPath: "Tests/AidokuPlatformTests",
        swift6: true,
        comment: "Paths, keychain, sandbox façade (iOS/macOS/Linux/Windows)"
    ),
    TargetSpec(
        name: "MarkdownCore",
        path: "Sources/MarkdownCore",
        kind: .target,
        internalDeps: [],
        optionalInternalDeps: [],
        externalProducts: [
            TargetSpec.ExternalProduct(name: "cmark-gfm", package: "swift-cmark"),
            TargetSpec.ExternalProduct(name: "cmark-gfm-extensions", package: "swift-cmark"),
        ],
        product: .library,
        testPath: "Tests/MarkdownCoreTests",
        swift6: true,
        comment: "Platform-agnostic markdown model (cmark-gfm)"
    ),
    TargetSpec(
        name: "AidokuPersistence",
        path: "Sources/AidokuPersistence",
        kind: .target,
        internalDeps: ["AidokuDomain"],
        optionalInternalDeps: [],
        // GRDB is declared in Package.swift only when this target exists (see packageDependencies).
        externalProducts: [TargetSpec.ExternalProduct(name: "GRDB", package: "GRDB.swift")],
        product: .library,
        testPath: "Tests/AidokuPersistenceTests",
        swift6: true,
        comment: "GRDB repositories / migrations"
    ),
    TargetSpec(
        name: "AidokuImages",
        path: "Sources/AidokuImages",
        kind: .target,
        internalDeps: ["AidokuDomain", "AidokuNetworking"],
        optionalInternalDeps: [],
        externalProducts: [
            TargetSpec.ExternalProduct(name: "SwiftCrossUI", package: "swift-cross-ui"),
            TargetSpec.ExternalProduct(name: "ImageFormats", package: "swift-image-formats"),
        ],
        product: .library,
        testPath: "Tests/AidokuImagesTests",
        swift6: true,
        comment: "Image fetch / decode / cache + CachedAsyncImage"
    ),
    TargetSpec(
        name: "AidokuUpscale",
        path: "Sources/AidokuUpscale",
        kind: .target,
        internalDeps: [],
        optionalInternalDeps: [],
        externalProducts: [],
        product: .library,
        testPath: "Tests/AidokuUpscaleTests",
        swift6: true,
        comment: "UpscaleEngine protocol + Null/CoreML engines"
    ),
    TargetSpec(
        name: "AidokuSources",
        path: "Sources/AidokuSources",
        kind: .target,
        internalDeps: ["AidokuDomain", "AidokuNetworking", "AidokuPlatform"],
        optionalInternalDeps: ["AidokuPersistence"],
        externalProducts: [
            TargetSpec.ExternalProduct(name: "ZIPFoundation", package: "ZIPFoundation"),
            TargetSpec.ExternalProduct(name: "SwiftSoup", package: "SwiftSoup"),
        ],
        product: .library,
        testPath: "Tests/AidokuSourcesTests",
        swift6: true,
        comment: "SourceService + host ABI + builtins"
    ),
    TargetSpec(
        name: "AidokuTracking",
        path: "Sources/AidokuTracking",
        kind: .target,
        internalDeps: ["AidokuDomain", "AidokuNetworking"],
        optionalInternalDeps: ["AidokuPersistence"],
        externalProducts: [],
        product: .library,
        testPath: "Tests/AidokuTrackingTests",
        swift6: true,
        comment: "Tracker clients + sync"
    ),
    TargetSpec(
        name: "AidokuDownloads",
        path: "Sources/AidokuDownloads",
        kind: .target,
        internalDeps: ["AidokuDomain", "AidokuNetworking", "AidokuImages"],
        optionalInternalDeps: ["AidokuPersistence"],
        externalProducts: [],
        product: .library,
        testPath: "Tests/AidokuDownloadsTests",
        swift6: true,
        comment: "Download queue + disk cache"
    ),
    TargetSpec(
        name: "AidokuBackup",
        path: "Sources/AidokuBackup",
        kind: .target,
        internalDeps: ["AidokuDomain", "AidokuPersistence"],
        optionalInternalDeps: [],
        externalProducts: [
            TargetSpec.ExternalProduct(name: "ZIPFoundation", package: "ZIPFoundation"),
        ],
        product: .library,
        testPath: "Tests/AidokuBackupTests",
        swift6: true,
        comment: "Backup export / import"
    ),
    TargetSpec(
        name: "MarkdownSCUI",
        path: "Sources/MarkdownSCUI",
        kind: .target,
        internalDeps: ["MarkdownCore"],
        optionalInternalDeps: [],
        externalProducts: [
            TargetSpec.ExternalProduct(name: "SwiftCrossUI", package: "swift-cross-ui"),
            TargetSpec.ExternalProduct(name: "ImageFormats", package: "swift-image-formats"),
        ],
        product: .library,
        testPath: "Tests/MarkdownSCUITests",
        swift6: true,
        comment: "SCUI markdown views (full MarkdownUI parity port)"
    ),
    TargetSpec(
        name: "AidokuServices",
        path: "Sources/AidokuServices",
        kind: .target,
        internalDeps: ["AidokuDomain"],
        optionalInternalDeps: [
            "AidokuPersistence",
            "AidokuNetworking",
            "AidokuSources",
            "AidokuTracking",
            "AidokuDownloads",
            "AidokuBackup",
            "AidokuImages",
            "AidokuPlatform",
            "AidokuUpscale",
        ],
        externalProducts: [],
        product: .library,
        testPath: nil,
        swift6: true,
        comment: "AppEnvironment composition root + service facades"
    ),
    TargetSpec(
        name: "AidokuReaderKit",
        path: "Sources/AidokuReaderKit",
        kind: .target,
        internalDeps: ["AidokuDomain", "AidokuImages", "MarkdownCore"],
        optionalInternalDeps: ["AidokuDownloads"],
        externalProducts: [],
        product: .library,
        testPath: "Tests/AidokuReaderKitTests",
        swift6: true,
        comment: "Headless reader state / layout"
    ),
    TargetSpec(
        name: "AidokuReaderApple",
        path: "Sources/AidokuReaderApple",
        kind: .target,
        internalDeps: ["AidokuReaderKit"],
        optionalInternalDeps: [],
        externalProducts: [
            TargetSpec.ExternalProduct(name: "SwiftCrossUI", package: "swift-cross-ui"),
        ],
        product: .library,
        testPath: nil,
        swift6: true,
        comment: "UIKit/AppKit reader escape hatch (no Texture; Apple only)"
    ),
    TargetSpec(
        name: "AidokuReaderDesktop",
        path: "Sources/AidokuReaderDesktop",
        kind: .target,
        internalDeps: ["AidokuReaderKit", "MarkdownSCUI"],
        optionalInternalDeps: [],
        externalProducts: [
            TargetSpec.ExternalProduct(name: "SwiftCrossUI", package: "swift-cross-ui"),
        ],
        product: .library,
        testPath: nil,
        swift6: true,
        comment: "SCUI desktop reader chrome (AppKit/Gtk/WinUI; no Android)"
    ),
    TargetSpec(
        name: "AidokuAppUI",
        path: "Sources/AidokuAppUI",
        kind: .target,
        internalDeps: ["AidokuDomain"],
        optionalInternalDeps: [
            "MarkdownSCUI",
            "AidokuReaderKit",
            "AidokuReaderApple",
            "AidokuReaderDesktop",
            "AidokuPlatform",
            "AidokuImages",
            "AidokuPersistence",
            "AidokuSources",
            "AidokuTracking",
            "AidokuDownloads",
            "AidokuBackup",
            "AidokuNetworking",
            "AidokuServices",
        ],
        externalProducts: [
            TargetSpec.ExternalProduct(name: "SwiftCrossUI", package: "swift-cross-ui"),
        ],
        product: .library,
        testPath: "Tests/AidokuAppUITests",
        swift6: true,
        comment: "SCUI shell + screens (iOS/macOS/Linux/Windows)"
    ),
    TargetSpec(
        name: "AidokuSCUIApp",
        path: "Sources/AidokuSCUIApp",
        kind: .executableTarget,
        internalDeps: ["AidokuAppUI"],
        optionalInternalDeps: [
            "AidokuDomain",
            "AidokuServices",
            "AidokuPersistence",
            "AidokuNetworking",
            "AidokuImages",
            "AidokuSources",
            "AidokuTracking",
            "AidokuDownloads",
            "AidokuBackup",
            "AidokuPlatform",
            "AidokuReaderDesktop",
            "AidokuReaderApple",
            "MarkdownSCUI",
            "AidokuUpscale",
        ],
        externalProducts: [
            TargetSpec.ExternalProduct(name: "SwiftCrossUI", package: "swift-cross-ui"),
            // DefaultBackend picks AppKit / UIKit / Gtk / WinUI at compile time.
            // Never AndroidBackend — Android is out of scope for this port.
            TargetSpec.ExternalProduct(name: "DefaultBackend", package: "swift-cross-ui"),
        ],
        product: .executable,
        testPath: nil,
        swift6: true,
        comment: "@main SCUI composition root (DefaultBackend; no Android)"
    ),
]

/// Optional package dependencies gated by target presence.
struct PackageDependency {
    var packageIdentityHint: String
    var snippet: String
    var requiredIfTargetPresent: String
}

let gatedPackageDependencies: [PackageDependency] = [
    PackageDependency(
        packageIdentityHint: "GRDB.swift",
        snippet: """
        .package(url: "https://github.com/groue/GRDB.swift.git", .upToNextMajor(from: "7.0.0")),
        """,
        requiredIfTargetPresent: "AidokuPersistence"
    ),
    PackageDependency(
        packageIdentityHint: "swift-cmark",
        snippet: """
        .package(url: "https://github.com/swiftlang/swift-cmark", from: "0.5.0"),
        """,
        requiredIfTargetPresent: "MarkdownCore"
    ),
    PackageDependency(
        packageIdentityHint: "swift-image-formats",
        snippet: """
        .package(url: "https://github.com/stackotter/swift-image-formats", .upToNextMinor(from: "0.5.0")),
        """,
        requiredIfTargetPresent: "AidokuImages"
    ),
]

// MARK: - FS helpers

let repoRoot: URL = {
    let cwd = URL(fileURLWithPath: FileManager.default.currentDirectoryPath, isDirectory: true)
    let scriptDirHint = URL(fileURLWithPath: CommandLine.arguments[0], isDirectory: false)
        .deletingLastPathComponent() // Scripts
        .deletingLastPathComponent() // repo root when invoked as Scripts/...
    if FileManager.default.fileExists(atPath: cwd.appendingPathComponent("Package.swift").path) {
        return cwd
    }
    if FileManager.default.fileExists(atPath: scriptDirHint.appendingPathComponent("Package.swift").path) {
        return scriptDirHint
    }
    return cwd
}()

/// Legacy / non-SCUI directories under Sources/ that the catalog does not manage.
let legacySourceDirs: Set<String> = [
    "Aidoku",
    "Aidoku_MacOS",
    "AidokuExec",
    "AidokuTests",
]

func existsDir(_ relative: String) -> Bool {
    var isDir: ObjCBool = false
    let path = repoRoot.appendingPathComponent(relative).path
    return FileManager.default.fileExists(atPath: path, isDirectory: &isDir) && isDir.boolValue
}

func hasSwiftSources(_ relative: String) -> Bool {
    let path = repoRoot.appendingPathComponent(relative).path
    guard let enumerator = FileManager.default.enumerator(atPath: path) else { return false }
    while let item = enumerator.nextObject() as? String {
        if item.hasSuffix(".swift") { return true }
    }
    return false
}

/// Scan Sources/ for module directories present on disk (top-level only).
func scanSourcesModules() -> [String] {
    let sources = repoRoot.appendingPathComponent("Sources")
    guard let names = try? FileManager.default.contentsOfDirectory(atPath: sources.path) else {
        return []
    }
    return names
        .filter { !$0.hasPrefix(".") }
        .filter { existsDir("Sources/\($0)") }
        .sorted()
}

// MARK: - Resolution

struct ResolvedTarget {
    var spec: TargetSpec
    var deps: [String]
    var external: [TargetSpec.ExternalProduct]
    var includeTest: Bool
}

func isForbiddenExternal(_ product: TargetSpec.ExternalProduct) -> Bool {
    if SCUIPlatformPolicy.forbiddenProducts.contains(product.name) {
        return true
    }
    let pkg = product.package.lowercased()
    let name = product.name.lowercased()
    for needle in SCUIPlatformPolicy.forbiddenPackageSubstrings {
        if pkg.contains(needle) || name.contains(needle) {
            return true
        }
    }
    return false
}

func sanitizeExternals(_ products: [TargetSpec.ExternalProduct], target: String) -> [TargetSpec.ExternalProduct] {
    var kept: [TargetSpec.ExternalProduct] = []
    for p in products {
        if isForbiddenExternal(p) {
            fputs(
                "warning: stripped forbidden external product \(p.name) (package \(p.package)) from \(target) — Android out of scope\n",
                stderr
            )
            continue
        }
        kept.append(p)
    }
    return kept
}

func resolvePresentTargets() -> [ResolvedTarget] {
    let presentNames = Set(scuiCatalog.filter { existsDir($0.path) }.map(\.name))

    var resolved: [ResolvedTarget] = []
    for spec in scuiCatalog {
        guard presentNames.contains(spec.name) else { continue }

        // Required internal deps must also be present; otherwise skip with warning.
        let missingRequired = spec.internalDeps.filter { !presentNames.contains($0) }
        if !missingRequired.isEmpty {
            fputs(
                "warning: skipping \(spec.name) — missing required deps: \(missingRequired.joined(separator: ", "))\n",
                stderr
            )
            continue
        }

        let optionals = spec.optionalInternalDeps.filter { presentNames.contains($0) }
        let deps = spec.internalDeps + optionals

        var externals = sanitizeExternals(spec.externalProducts, target: spec.name)
        if !presentNames.contains("AidokuPersistence") {
            externals.removeAll { $0.package == "GRDB.swift" }
        }
        // ZIPFoundation is always declared for legacy Aidoku.
        // GRDB: only include product ref if AidokuPersistence is present (gated dep added).

        let includeTest: Bool = {
            guard let testPath = spec.testPath else { return false }
            return existsDir(testPath) && hasSwiftSources(testPath)
        }()

        resolved.append(
            ResolvedTarget(spec: spec, deps: deps, external: externals, includeTest: includeTest)
        )
    }
    return resolved
}

// MARK: - Codegen

let productsBegin = "// BEGIN SCUI PRODUCTS (generated by Scripts/merge-scui-package.swift)"
let productsEnd = "// END SCUI PRODUCTS"
let depsBegin = "// BEGIN SCUI GATED DEPENDENCIES (generated by Scripts/merge-scui-package.swift)"
let depsEnd = "// END SCUI GATED DEPENDENCIES"
let targetsBegin = "// BEGIN SCUI TARGETS (generated by Scripts/merge-scui-package.swift)"
let targetsEnd = "// END SCUI TARGETS"

func indent(_ level: Int) -> String { String(repeating: " ", count: level) }

func renderDependencyList(_ deps: [String], external: [TargetSpec.ExternalProduct], indent level: Int) -> String {
    let pad = indent(level)
    var lines: [String] = ["dependencies: ["]
    for d in deps {
        lines.append("\(pad)    \"\(d)\",")
    }
    for e in external {
        lines.append("\(pad)    .product(name: \"\(e.name)\", package: \"\(e.package)\"),")
    }
    lines.append("\(pad)],")
    return lines.joined(separator: "\n")
}

func renderProducts(_ resolved: [ResolvedTarget]) -> String {
    var lines: [String] = [productsBegin]
    lines.append(
        "        // Cross-platform SCUI products (iOS/macOS/Linux/Windows; Android out of scope)"
    )
    lines.append("        // Only modules present under Sources/")
    for r in resolved {
        guard let product = r.spec.product else { continue }
        switch product {
        case .library:
            lines.append("        .library(name: \"\(r.spec.name)\", targets: [\"\(r.spec.name)\"]),")
        case .executable:
            lines.append("        .executable(name: \"\(r.spec.name)\", targets: [\"\(r.spec.name)\"]),")
        }
    }
    lines.append("        \(productsEnd)")
    return lines.joined(separator: "\n")
}

func renderGatedDependencies(_ resolved: [ResolvedTarget]) -> String {
    let names = Set(resolved.map(\.spec.name))
    var lines: [String] = [depsBegin]
    for dep in gatedPackageDependencies {
        if names.contains(dep.requiredIfTargetPresent) {
            lines.append("        // required by \(dep.requiredIfTargetPresent)")
            lines.append("        \(dep.snippet.trimmingCharacters(in: .whitespacesAndNewlines))")
        } else {
            lines.append(
                "        // deferred: \(dep.packageIdentityHint) (enable when Sources/\(dep.requiredIfTargetPresent) exists)"
            )
        }
    }
    lines.append("        \(depsEnd)")
    return lines.joined(separator: "\n")
}

func renderTargets(_ resolved: [ResolvedTarget]) -> String {
    var lines: [String] = [targetsBegin]
    lines.append("        // ─── SCUI / Swift 6 modules (generated; do not hand-edit between markers) ───")
    lines.append(
        "        // Platforms: iOS, macOS, Linux, Windows. No AndroidBackend product edges."
    )
    for r in resolved {
        lines.append("        // \(r.spec.comment)")
        let kind = r.spec.kind.rawValue
        lines.append("        .\(kind)(")
        lines.append("            name: \"\(r.spec.name)\",")
        lines.append("            \(renderDependencyList(r.deps, external: r.external, indent: 12))")
        lines.append("            path: \"\(r.spec.path)\",")
        if r.spec.swift6 {
            lines.append("            swiftSettings: [")
            lines.append("                .swiftLanguageMode(.v6),")
            lines.append("            ]")
        }
        lines.append("        ),")

        if r.includeTest, let testPath = r.spec.testPath {
            let testName = "\(r.spec.name)Tests"
            lines.append("        .testTarget(")
            lines.append("            name: \"\(testName)\",")
            lines.append("            dependencies: [\"\(r.spec.name)\"],")
            lines.append("            path: \"\(testPath)\",")
            lines.append("            swiftSettings: [")
            lines.append("                .swiftLanguageMode(.v6),")
            lines.append("            ]")
            lines.append("        ),")
        }
    }
    lines.append("        \(targetsEnd)")
    return lines.joined(separator: "\n")
}

func replaceMarkedSection(in source: String, begin: String, end: String, replacement: String) throws -> String {
    guard let beginRange = source.range(of: begin),
          let endRange = source.range(of: end, range: beginRange.upperBound..<source.endIndex)
    else {
        throw NSError(
            domain: "merge-scui-package",
            code: 1,
            userInfo: [
                NSLocalizedDescriptionKey:
                    "Missing markers \(begin) … \(end) in Package.swift. Insert them before running --write.",
            ]
        )
    }
    let full = beginRange.lowerBound..<endRange.upperBound
    return source.replacingCharacters(in: full, with: replacement)
}

// MARK: - Main

let args = Set(CommandLine.arguments.dropFirst())
let write = args.contains("--write")
let check = args.contains("--check")
let help = args.contains("--help") || args.contains("-h")

if help {
    print(
        """
        merge-scui-package.swift — regenerate SCUI sections of Package.swift from Sources/

        Platforms: \(SCUIPlatformPolicy.supported.joined(separator: ", "))
        Out of scope: Android (never emit AndroidBackend)

        Options:
          (default)   Print present/missing plan and generated snippets
          --write     Rewrite marked sections in Package.swift
          --check     Exit 1 if Package.swift markers are out of date
          --help      Show this help

        Markers required in Package.swift:
          \(productsBegin)
          \(productsEnd)
          \(depsBegin)
          \(depsEnd)
          \(targetsBegin)
          \(targetsEnd)
        """
    )
    exit(0)
}

let diskModules = scanSourcesModules()
let catalogNames = Set(scuiCatalog.map(\.name))
let uncataloged = diskModules.filter { !catalogNames.contains($0) && !legacySourceDirs.contains($0) }
let legacyOnDisk = diskModules.filter { legacySourceDirs.contains($0) }

let resolved = resolvePresentTargets()
let present = Set(resolved.map(\.spec.name))
let missing = scuiCatalog.map(\.name).filter { !present.contains($0) }

print("Repo root: \(repoRoot.path)")
print("Platform policy: \(SCUIPlatformPolicy.supported.joined(separator: ", ")) (Android excluded)")
print("Sources/ scan (\(diskModules.count) top-level dirs): \(diskModules.joined(separator: ", "))")
print("Legacy (not managed by SCUI catalog): \(legacyOnDisk.joined(separator: ", "))")
if !uncataloged.isEmpty {
    fputs(
        "warning: Sources/ modules not in SCUI catalog: \(uncataloged.joined(separator: ", "))\n",
        stderr
    )
}
print("Present SCUI modules (\(present.count)):")
for r in resolved {
    let test = r.includeTest ? " +tests" : ""
    let deps = r.deps.isEmpty ? "∅" : r.deps.joined(separator: ", ")
    print("  ✓ \(r.spec.name)\(test)  →  [\(deps)]")
}
print("Missing (commented / not declared) (\(missing.count)):")
for name in missing {
    print("  · \(name)")
}

let productsBlock = renderProducts(resolved)
let depsBlock = renderGatedDependencies(resolved)
let targetsBlock = renderTargets(resolved)

if !write && !check {
    print("\n--- products ---\n\(productsBlock)")
    print("\n--- gated dependencies ---\n\(depsBlock)")
    print("\n--- targets ---\n\(targetsBlock)")
    print("\nDry-run only. Pass --write to update Package.swift.")
    exit(0)
}

let packageURL = repoRoot.appendingPathComponent("Package.swift")
guard let original = try? String(contentsOf: packageURL, encoding: .utf8) else {
    fputs("error: cannot read \(packageURL.path)\n", stderr)
    exit(2)
}

// Defensive: refuse to write if original Package.swift somehow references AndroidBackend
// outside legacy comments (we still strip from generated sections).
if original.contains("AndroidBackend") {
    fputs(
        "warning: Package.swift currently mentions AndroidBackend — generated SCUI sections will not include it\n",
        stderr
    )
}

do {
    var updated = original
    updated = try replaceMarkedSection(
        in: updated, begin: productsBegin, end: productsEnd, replacement: productsBlock
    )
    updated = try replaceMarkedSection(
        in: updated, begin: depsBegin, end: depsEnd, replacement: depsBlock
    )
    updated = try replaceMarkedSection(
        in: updated, begin: targetsBegin, end: targetsEnd, replacement: targetsBlock
    )

    // Strip any accidental AndroidBackend product lines that might have been hand-edited
    // into SCUI sections before regeneration (post-pass is belt-and-suspenders).
    if updated.contains("AndroidBackend") {
        let filtered = updated
            .split(separator: "\n", omittingEmptySubsequences: false)
            .filter { !$0.contains("AndroidBackend") }
            .joined(separator: "\n")
        updated = filtered
        fputs("warning: removed residual AndroidBackend lines from Package.swift\n", stderr)
    }

    if check {
        if updated == original {
            print("Package.swift SCUI sections are up to date.")
            exit(0)
        } else {
            fputs("Package.swift SCUI sections are STALE. Run: swift Scripts/merge-scui-package.swift --write\n", stderr)
            exit(1)
        }
    }

    if write {
        try updated.write(to: packageURL, atomically: true, encoding: .utf8)
        print("Wrote SCUI sections → \(packageURL.path)")
    }
} catch {
    fputs("error: \(error.localizedDescription)\n", stderr)
    exit(2)
}
