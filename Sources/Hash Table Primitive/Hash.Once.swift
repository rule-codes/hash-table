extension Hash {
    /// A value with its hash, worked out once: a table looked up by it many times hashes the value's content once,
    /// and compares content only where the hashes are equal.
    public struct Once<Value: Hashable> {
        public let value: Value
        public let hash: Int

        @inlinable
        public init(_ value: Value) {
            self.value = value
            self.hash = value.hashValue
        }
    }
}

extension Hash.Once: Sendable where Value: Sendable {}

extension Hash.Once: Hashable {
    @inlinable
    public static func == (first: Self, second: Self) -> Bool {
        first.hash == second.hash && first.value == second.value
    }

    @inlinable
    public func hash(into hasher: inout Hasher) {
        hasher.combine(hash)
    }
}
