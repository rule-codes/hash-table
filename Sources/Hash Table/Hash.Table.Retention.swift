extension Hash.Table where Element: ~Copyable {

    /// What a removal of every member does with the storage of the table.
    public enum Retention: Sendable, Hashable {

        /// The storage stays allocated at its capacity, so the members that follow need no new allocation.
        case kept

        /// The storage is freed, as for a table made with no capacity; the next insert allocates again.
        case released
    }
}
