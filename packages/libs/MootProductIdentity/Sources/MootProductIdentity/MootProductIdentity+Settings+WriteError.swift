// MootProductIdentity+Settings+WriteError.swift — why a settings writer left config.json unchanged.

extension MootProductIdentity.Settings {

    /// Why `writeValues` or `removeValues` refused to write and left the file
    /// unchanged: the path cannot be examined, the link chain loops or exceeds 40 links,
    /// the file cannot be read (a directory included) or its text fails `ConfigJSONText.readable`,
    /// the root or the section is not a JSON object, the new contents cannot be
    /// encoded, or the write failed.
    public struct WriteError: Error, Equatable, Sendable, CustomStringConvertible {
        public let reason: String
        public init(_ reason: String) { self.reason = reason }
        public var description: String { reason }
    }
}
