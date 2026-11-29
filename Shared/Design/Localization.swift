import Foundation

/// Small bilingual copy boundary, shared by both applications.
/// Keep user-visible prose here or pass both translations at its call site.
enum L10n {
    static func text(_ english: String, _ italian: String) -> String {
        let language = Locale.preferredLanguages.first ?? Locale.current.identifier
        return language.hasPrefix("it") ? italian : english
    }
}
