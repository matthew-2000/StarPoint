import Foundation

/// Small bilingual copy boundary, shared by both applications.
/// Keep user-visible prose here or pass both translations at its call site.
enum L10n {
    static func text(_ english: String, _ italian: String) -> String {
        let language = Locale.preferredLanguages.first ?? Locale.current.identifier
        return language.hasPrefix("it") ? italian : english
    }

    /// Formatting locale matching the copy language chosen above, so dates and
    /// relative times follow the Italian/English interface rather than the region.
    static var locale: Locale {
        let language = Locale.preferredLanguages.first ?? Locale.current.identifier
        return Locale(identifier: language.hasPrefix("it") || language.hasPrefix("en") ? language : "en")
    }
}
