public import Hash
public import Hash_Table

extension Hash.Table where Element: ~Copyable {

    public enum Laws {}
}

extension Hash.Table.Laws where Element: ~Copyable {

    @inlinable
    public static func soundness<T: Hash.Table<Element>.`Protocol` & ~Copyable>(
        _ table: borrowing T,
        forHash hashValue: Hash.Value,
        equals: (T.Position) -> Bool
    ) -> Bool {
        table.position(forHash: hashValue, equals: equals).map(equals) ?? true
    }

    @inlinable
    public static func agreement<T: Hash.Table<Element>.`Protocol` & ~Copyable>(
        _ table: borrowing T,
        forHash hashValue: Hash.Value,
        equals: (T.Position) -> Bool
    ) -> Bool where T.Position: Equatable {
        let plain = table.position(forHash: hashValue, equals: equals)
        let carried = table.position(forHash: hashValue, context: ()) { position, _ in equals(position) }
        return plain == carried
    }
}
