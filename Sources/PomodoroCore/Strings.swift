import Foundation

public struct Strings {
    public static let main = Strings(bundle: .main)

    private let bundle: Bundle

    public init(bundle: Bundle) {
        self.bundle = bundle
    }

    public func callAsFunction(_ key: String.LocalizationValue) -> String {
        String(localized: key, bundle: bundle)
    }
}
