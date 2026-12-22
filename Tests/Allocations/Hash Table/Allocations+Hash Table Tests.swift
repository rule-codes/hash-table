#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Buffer
    import Hash
    import Hash_Table
    import Index
    import Testing

    private typealias Table = Hash.Table<Int>

    extension Allocations {
        private static let first = Hash.Value(_unchecked: 11)
        private static let second = Hash.Value(_unchecked: 23)
        // SAFETY: the counted suite is serialized; each test body leaves this fixture as it found it.
        nonisolated(unsafe) private static var table: Table = {
            var made = Table(minimumCapacity: 8)
            made.insert(position: 0, hashValue: Self.first, equals: { _ in false })
            return made
        }()

        @Test
        func `Table insert by hand`() {
            Self.record("Hash.Table.insert(position:hashValue:equals:)", expected: 0) {
                Self.table.insert(position: 1, hashValue: Self.second, equals: { _ in false })
                Benchmark.consume(Self.table.remove(hashValue: Self.second, equals: { $0 == 1 }))
            }
        }

        @Test
        func `Table insert context by hand`() {
            Self.record("Hash.Table.insert(position:hashValue:context:equals:)", expected: 0) {
                Self.table.insert(position: 1, hashValue: Self.second, context: 0, equals: { _, _ in false })
                Benchmark.consume(Self.table.remove(hashValue: Self.second, equals: { $0 == 1 }))
            }
        }

        @Test
        func `Table insert unchecked by hand`() {
            Self.record("Hash.Table.insert(_unchecked:position:hashValue:)", expected: 0) {
                Self.table.insert(_unchecked: (), position: 1, hashValue: Self.second)
                Benchmark.consume(Self.table.remove(hashValue: Self.second, equals: { $0 == 1 }))
            }
        }

        @Test
        func `Table remove by hand`() {
            Self.record("Hash.Table.remove(hashValue:equals:)", expected: 0) {
                Self.table.insert(position: 1, hashValue: Self.second, equals: { _ in false })
                Benchmark.consume(Self.table.remove(hashValue: Self.second, equals: { $0 == 1 }))
            }
        }

        @Test
        func `Table remove context by hand`() {
            Self.record("Hash.Table.remove(hashValue:context:equals:)", expected: 0) {
                Self.table.insert(position: 1, hashValue: Self.second, equals: { _ in false })
                Benchmark.consume(
                    Self.table.remove(hashValue: Self.second, context: 1, equals: { position, _ in position == 1 })
                )
            }
        }

        @Test
        func `Table position by hand`() {
            Self.record("Hash.Table.position(forHash:equals:)", expected: 0) {
                Benchmark.consume(Self.table.position(forHash: Self.first, equals: { $0 == 0 }))
            }
        }

        @Test
        func `Table position context by hand`() {
            Self.record("Hash.Table.position(forHash:context:equals:)", expected: 0) {
                Benchmark.consume(Self.table.position(forHash: Self.first, context: 0, equals: { $0 == $1 }))
            }
        }

        @Test
        func `Table index by hand`() {
            Self.record("Hash.Table.index(forHash:equals:)", expected: 0) {
                Benchmark.consume(Self.table.index(forHash: Self.first, equals: { $0 == 0 }))
            }
        }

        @Test
        func `Table contains by hand`() {
            Self.record("Hash.Table.contains(hashValue:equals:)", expected: 0) {
                Benchmark.consume(Self.table.contains(hashValue: Self.first, equals: { $0 == 0 }))
            }
        }

        @Test
        func `Table contains context by hand`() {
            Self.record("Hash.Table.contains(forHash:context:equals:)", expected: 0) {
                Benchmark.consume(Self.table.contains(forHash: Self.first, context: 0, equals: { $0 == $1 }))
            }
        }

        @Test
        func `Table bucket by hand`() {
            Self.record("Hash.Table.bucket", expected: 0) {
                Benchmark.consume(Self.table.bucket.next(0))
            }
        }

        @Test
        func `Table bucket next by hand`() {
            Self.record("Property.Inout.Typed.next(_:)", expected: 0) {
                Benchmark.consume(Self.table.bucket.next(1))
            }
        }

        @Test
        func `Table remove all by hand`() {
            Self.record("Hash.Table.removeAll(capacity:)", expected: 0) {
                var made = Table(minimumCapacity: 0)
                made.removeAll(capacity: .kept)
                Benchmark.consume(made.count)
            }
        }
    }
#endif
