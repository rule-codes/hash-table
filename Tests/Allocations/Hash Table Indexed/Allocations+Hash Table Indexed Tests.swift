#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Buffer
    import Buffer_Linear
    import Buffer_Sharing
    import Hash
    import Hash_Table
    import Hash_Table_Indexed
    import Index
    import Memory
    import Storage
    import Testing

    private typealias Column = Buffer<Storage<Memory.Allocator<Memory.Heap>>.Contiguous<Int>>.Linear
    private typealias Indexed = Hash.Indexed<Column>

    extension Allocations {
        private static let seven = Hash.Value(_unchecked: 7.hashValue)

        private static func filled() -> Indexed {
            var made = Indexed(minimumCapacity: .init(clamping: 4))
            _ = made.insert(1)
            return made
        }

        @Test
        func `Indexed init by hand`() {
            Self.record("__HashIndexed.init(minimumCapacity:)", expected: 2) {
                let made = Indexed(minimumCapacity: .init(clamping: 4))
                Benchmark.consume(made.count)
            }
        }

        @Test
        func `Indexed init elements by hand`() {
            Self.record("__HashIndexed.init(elements:)", expected: 2) {
                var column = Column(minimumCapacity: .init(clamping: 4))
                column.append(1)
                column.append(7)
                Benchmark.consume(Indexed(elements: column)?.count)
            }
        }

        @Test
        func `Indexed reserve by hand`() {
            var set = Self.filled()
            Self.record("__HashIndexed.reserve(minimum:)", expected: 1) {
                set.reserve(minimum: .init(clamping: 100))
                Benchmark.consume(set.capacity)
            }
        }

        @Test
        func `Indexed with span by hand`() {
            let set = Self.filled()
            Self.record("__HashIndexed.withSpan(_:)", expected: 0) {
                Benchmark.consume(set.withSpan { $0.count })
            }
        }

        @Test
        func `Indexed capacity by hand`() {
            let set = Self.filled()
            Self.record("__HashIndexed.capacity", expected: 0) { Benchmark.consume(set.capacity) }
        }

        @Test
        func `Indexed count by hand`() {
            let set = Self.filled()
            Self.record("__HashIndexed.count", expected: 0) { Benchmark.consume(set.count) }
        }

        @Test
        func `Indexed isEmpty by hand`() {
            let set = Self.filled()
            Self.record("__HashIndexed.isEmpty", expected: 0) { Benchmark.consume(set.isEmpty) }
        }

        @Test
        func `Indexed contains by hand`() {
            let set = Self.filled()
            Self.record("__HashIndexed.contains(_:)", expected: 0) { Benchmark.consume(set.contains(1)) }
        }

        @Test
        func `Indexed position of by hand`() {
            let set = Self.filled()
            Self.record("__HashIndexed.position(of:)", expected: 0) { Benchmark.consume(set.position(of: 1)) }
        }

        @Test
        func `Indexed subscript by hand`() {
            let set = Self.filled()
            Self.record("__HashIndexed.subscript(_:)", expected: 0) { Benchmark.consume(set[0]) }
        }

        @Test
        func `Indexed for each by hand`() {
            let set = Self.filled()
            Self.record("__HashIndexed.forEach(_:)", expected: 0) { set.forEach { Benchmark.consume($0) } }
        }

        @Test
        func `Indexed insert by hand`() {
            var set = Self.filled()
            Self.record("__HashIndexed.insert(_:)", expected: 0) {
                Benchmark.consume(set.insert(7))
                Benchmark.consume(set.remove(7))
            }
        }

        @Test
        func `Indexed remove by hand`() {
            var set = Self.filled()
            Self.record("__HashIndexed.remove(_:)", expected: 0) {
                Benchmark.consume(set.insert(7))
                Benchmark.consume(set.remove(7))
            }
        }

        @Test
        func `Indexed insert at by hand`() {
            var set = Self.filled()
            Self.record("__HashIndexed.insert(_:at:)", expected: 0) {
                Benchmark.consume(set.insert(7))
                Benchmark.consume(set.remove(7))
                Benchmark.consume(set.insert(7, at: 0))
                Benchmark.consume(set.remove(7))
            }
        }

        @Test
        func `Indexed remove at by hand`() {
            var set = Self.filled()
            Self.record("__HashIndexed.remove(at:)", expected: 0) {
                Benchmark.consume(set.insert(7))
                Benchmark.consume(set.remove(at: 1))
            }
        }

        @Test
        func `Indexed remove in by hand`() {
            var set = Self.filled()
            Self.record("__HashIndexed.remove(in:)", expected: 0) {
                Benchmark.consume(set.insert(7))
                Benchmark.consume(set.remove(in: 1..<2))
            }
        }

        @Test
        func `Indexed remove all where by hand`() {
            var set = Self.filled()
            Self.record("__HashIndexed.removeAll(where:)", expected: 0) {
                Benchmark.consume(set.insert(7))
                set.removeAll { $0 == 7 }
            }
        }

        @Test
        func `Indexed replace at by hand`() {
            var set = Self.filled()
            Self.record("__HashIndexed.replace(at:with:)", expected: 0) {
                Benchmark.consume(set.insert(7))
                Benchmark.consume(set.replace(at: 1, with: 7))
                Benchmark.consume(set.remove(7))
            }
        }

        @Test
        func `Indexed swap by hand`() {
            var set = Self.filled()
            Self.record("__HashIndexed.swap(at:with:)", expected: 0) {
                Benchmark.consume(set.insert(7))
                Benchmark.consume(set.swap(at: 0, with: 1))
                Benchmark.consume(set.remove(7))
            }
        }

        @Test
        func `Indexed swap at by hand`() {
            var set = Self.filled()
            Self.record("__HashIndexed.swapAt(_:_:)", expected: 0) {
                Benchmark.consume(set.insert(7))
                set.swapAt(0, 1)
                Benchmark.consume(set.remove(7))
            }
        }

        @Test
        func `Indexed move to by hand`() {
            var set = Self.filled()
            Self.record("__HashIndexed.move(at:to:)", expected: 0) {
                Benchmark.consume(set.insert(7))
                Benchmark.consume(set.move(at: 1, to: 0))
                Benchmark.consume(set.remove(7))
            }
        }

        @Test
        func `Indexed reverse by hand`() {
            var set = Self.filled()
            Self.record("__HashIndexed.reverse()", expected: 0) {
                Benchmark.consume(set.insert(7))
                set.reverse()
                Benchmark.consume(set.remove(7))
            }
        }

        @Test
        func `Indexed shuffle by hand`() {
            var set = Self.filled()
            Self.record("__HashIndexed.shuffle(using:)", expected: 0) {
                Benchmark.consume(set.insert(7))
                var generator = SystemRandomNumberGenerator()
                set.shuffle(using: &generator)
                Benchmark.consume(set.remove(7))
            }
        }

        @Test
        func `Indexed partition by hand`() {
            var set = Self.filled()
            Self.record("__HashIndexed.partition(by:)", expected: 0) {
                Benchmark.consume(set.insert(7))
                Benchmark.consume(set.partition { $0 == 1 })
                Benchmark.consume(set.remove(7))
            }
        }

        @Test
        func `Indexed sort by hand`() {
            var set = Self.filled()
            Self.record("__HashIndexed.sort()", expected: 1) {
                Benchmark.consume(set.insert(7))
                set.sort()
                Benchmark.consume(set.remove(7))
            }
        }

        @Test
        func `Indexed sort by by hand`() {
            var set = Self.filled()
            Self.record("__HashIndexed.sort(by:)", expected: 1) {
                Benchmark.consume(set.insert(7))
                set.sort { $0 > $1 }
                Benchmark.consume(set.remove(7))
            }
        }

        @Test
        func `Indexed position matching by hand`() {
            let set = Self.filled()
            Self.record("__HashIndexed.position(matching:context:equals:)", expected: 0) {
                Benchmark.consume(
                    set.position(matching: Hash.Value(_unchecked: 1.hashValue), context: 1) { $0 == $1 }
                )
            }
        }

        @Test
        func `Indexed remove matching by hand`() {
            var set = Self.filled()
            Self.record("__HashIndexed.remove(matching:context:equals:)", expected: 0) {
                Benchmark.consume(set.insert(7))
                Benchmark.consume(set.remove(matching: Self.seven, context: 7) { $0 == $1 })
            }
        }

        @Test
        func `Indexed initialize by hand`() {
            var set = Self.filled()
            Self.record("__HashIndexed.initialize(at:to:)", expected: 0) {
                set.initialize(at: 1, to: 7)
                Benchmark.consume(set.move(at: 1))
            }
        }

        @Test
        func `Indexed move by hand`() {
            var set = Self.filled()
            Self.record("__HashIndexed.move(at:)", expected: 0) {
                set.initialize(at: 1, to: 7)
                Benchmark.consume(set.move(at: 1))
            }
        }

        @Test
        func `Indexed remove all by hand`() {
            Self.record("__HashIndexed.removeAll()", expected: 2) {
                var made = Indexed(minimumCapacity: .init(clamping: 4))
                _ = made.insert(1)
                made.removeAll()
                Benchmark.consume(made.count)
            }
        }

        @Test
        func `Indexed remove all capacity by hand`() {
            Self.record("__HashIndexed.removeAll(capacity:)", expected: 2) {
                var made = Indexed(minimumCapacity: .init(clamping: 4))
                _ = made.insert(1)
                made.removeAll(capacity: .kept)
                Benchmark.consume(made.count)
            }
        }

        @Test
        func `Indexed clone by hand`() {
            let set = Self.filled()
            Self.record("__HashIndexed.clone()", expected: 2) {
                let made = set.clone()
                Benchmark.consume(made.count)
            }
        }

        @Test
        func `Indexed shared init by hand`() {
            Self.record(
                "__BufferShared.init(_: Hash.Indexed<Buffer<Storage<Memory.Allocator<Resource>>.Contiguous<Element>>.Linear>)",
                expected: 3
            ) {
                let made = Buffer<Indexed>.Shared(Indexed(minimumCapacity: .init(clamping: 4)))
                Benchmark.consume(made.count)
            }
        }
    }
#endif
