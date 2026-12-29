#!/usr/bin/env swift

// Restore docComment and source location metadata on @_exported symbols.
//
// Swift's -emit-symbol-graph drops docComment and location fields for symbols
// re-exported via `@_exported import`, leaving the Airwallex umbrella symbol
// graph with declarations but no documentation. This script copies those fields
// from the sub-module symbol graphs (matched by precise USR) into the Airwallex
// umbrella symbol graph(s).

import Foundation

enum ScriptError: LocalizedError {
    case message(String)

    var errorDescription: String? {
        switch self {
        case .message(let text): return text
        }
    }
}

func printError(_ text: String) {
    FileHandle.standardError.write(Data((text + "\n").utf8))
}

func findSymbolGraphs(in directory: URL) -> [URL] {
    guard let enumerator = FileManager.default.enumerator(
        at: directory,
        includingPropertiesForKeys: nil
    ) else {
        return []
    }
    var result: [URL] = []
    for case let url as URL in enumerator where url.lastPathComponent.hasSuffix(".symbols.json") {
        result.append(url)
    }
    return result.sorted { $0.path < $1.path }
}

func loadJSON(from url: URL) throws -> [String: Any] {
    let data = try Data(contentsOf: url)
    guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
        throw ScriptError.message("Expected JSON object in \(url.path)")
    }
    return json
}

func enrichSymbolGraphs(intermediatesDir: URL, outputDir: URL) throws -> Int {
    try FileManager.default.createDirectory(at: outputDir, withIntermediateDirectories: true)

    let allGraphs = findSymbolGraphs(in: intermediatesDir)
    let umbrellaGraphs = allGraphs.filter { url in
        let name = url.lastPathComponent
        return name == "Airwallex.symbols.json" || name.hasPrefix("Airwallex@")
    }
    guard !umbrellaGraphs.isEmpty else {
        throw ScriptError.message("Airwallex.symbols.json not found under \(intermediatesDir.path)")
    }
    let umbrellaSet = Set(umbrellaGraphs)

    var docsByUSR: [String: Any] = [:]
    var locationsByUSR: [String: Any] = [:]
    for graphURL in allGraphs where !umbrellaSet.contains(graphURL) {
        let json = try loadJSON(from: graphURL)
        let symbols = json["symbols"] as? [[String: Any]] ?? []
        for symbol in symbols {
            guard let identifier = symbol["identifier"] as? [String: Any],
                  let usr = identifier["precise"] as? String,
                  !usr.isEmpty else {
                continue
            }
            if let docComment = symbol["docComment"] {
                docsByUSR[usr] = docComment
            }
            if let location = symbol["location"] {
                locationsByUSR[usr] = location
            }
        }
    }

    var restored = 0
    for graphURL in umbrellaGraphs {
        var json = try loadJSON(from: graphURL)
        var symbols = json["symbols"] as? [[String: Any]] ?? []
        for index in symbols.indices {
            guard let identifier = symbols[index]["identifier"] as? [String: Any],
                  let usr = identifier["precise"] as? String,
                  !usr.isEmpty else {
                continue
            }
            if symbols[index]["docComment"] == nil, let docComment = docsByUSR[usr] {
                symbols[index]["docComment"] = docComment
                restored += 1
            }
            if symbols[index]["location"] == nil, let location = locationsByUSR[usr] {
                symbols[index]["location"] = location
            }
        }
        json["symbols"] = symbols

        let outURL = outputDir.appendingPathComponent(graphURL.lastPathComponent)
        let outData = try JSONSerialization.data(withJSONObject: json)
        try outData.write(to: outURL)
    }

    print("Restored \(restored) doc comments into \(umbrellaGraphs.count) Airwallex symbol graph(s)")
    if restored == 0 {
        throw ScriptError.message(
            "Expected to restore doc comments from sub-module symbol graphs, but restored 0"
        )
    }
    return restored
}

let args = CommandLine.arguments
guard args.count == 3 else {
    printError("Usage: enrich-symbol-graphs.swift <intermediates_dir> <output_dir>")
    exit(1)
}

do {
    _ = try enrichSymbolGraphs(
        intermediatesDir: URL(fileURLWithPath: args[1]),
        outputDir: URL(fileURLWithPath: args[2])
    )
} catch {
    printError("✗ Error: \(error.localizedDescription)")
    exit(1)
}
