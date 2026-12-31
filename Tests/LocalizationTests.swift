import Foundation

let app = Bundle(path: CommandLine.arguments[1])!
precondition(app.developmentLocalization == "en")
precondition(Set(app.localizations) == ["en", "zh-Hans"])

func translations(_ language: String) throws -> [String: String] {
    let url = app.resourceURL!.appendingPathComponent("\(language).lproj/Localizable.strings")
    return try PropertyListDecoder().decode([String: String].self, from: Data(contentsOf: url))
}

func placeholders(_ text: String) -> [Substring] {
    text.matches(of: #/%(?:lld|@)/#).map { $0.output }
}

let english = try translations("en")
let chinese = try translations("zh-Hans")
precondition(!english.isEmpty && english.keys == chinese.keys)
for (key, value) in english {
    let translated = chinese[key]!
    precondition(!translated.isEmpty, "Empty translation for \(key)")
    precondition(placeholders(key) == placeholders(value) && placeholders(value) == placeholders(translated),
                 "Format mismatch for \(key)")
}
print("Verified \(english.count) English and Simplified Chinese strings")
