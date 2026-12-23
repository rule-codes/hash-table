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
        // SAFETY: the counted suite is serialized; each test body leaves this fixture as it found it.
        nonisolated(unsafe) private static var set: Indexed = {
            var made = Indexed(minimumCapacity: 4)
            _ = made.insert(1)
            return made
        }()

        @Test
        func `Indexed init by hand`() {
            Self.record("__HashIndexed.init(minimumCapacity:)", expected: 4) {
                let made = Indexed(minimumCapacity: 4)
                Benchmark.consume(made.count)
            }
        }

        @Test
        func `Indexed capacity by hand`() {
            Self.record("__HashIndexed.capacity", expected: 0) { Benchmark.consume(Self.set.capacity) }
        }

        @Test
        func `Indexed count by hand`() {
            Self.record("__HashIndexed.count", expected: 0) { Benchmark.consume(Self.set.count) }
        }

        @Test
        func `Indexed isEmpty by hand`() {
            Self.record("__HashIndexed.isEmpty", expected: 0) { Benchmark.consume(Self.set.isEmpty) }
        }

        @Test
        func `Indexed contains by hand`() {
            Self.record("__HashIndexed.contains(_:)", expected: 0) { Benchmark.consume(Self.set.contains(1)) }
        }

        @Test
        func `Indexed position of by hand`() {
            Self.record("__HashIndexed.position(of:)", expected: 0) { Benchmark.consume(Self.set.position(of: 1)) }
        }

        @Test
        func `Indexed subscript by hand`() {
            Self.record("__HashIndexed.subscript(_:)", expected: 0) { Benchmark.consume(Self.set[0]) }
        }

        @Test
        func `Indexed for each by hand`() {
            Self.record("__HashIndexed.forEach(_:)", expected: 0) { Self.set.forEach { Benchmark.consume($0) } }
        }

        @Test
        func `Indexed insert by hand`() {
            Self.record("__HashIndexed.insert(_:)", expected: 0) {
                Benchmark.consume(Self.set.insert(7))
                Benchmark.consume(Self.set.remove(7))
            }
        }

        @Test
        func `Indexed remove by hand`() {
            Self.record("__HashIndexed.remove(_:)", expected: 0) {
                Benchmark.consume(Self.set.insert(7))
                Benchmark.consume(Self.set.remove(7))
            }
        }

        @Test
        func `Indexed insert at by hand`() {
            Self.record("__HashIndexed.insert(_:at:)", expected: 0) {
                Benchmark.consume(Self.set.insert(7))
                Benchmark.consume(Self.set.remove(7))
                Benchmark.consume(Self.set.insert(7, at: 0))
                Benchmark.consume(Self.set.remove(7))
            }
        }

        @Test
        func `Indexed remove at by hand`() {
            Self.record("__HashIndexed.remove(at:)", expected: 0) {
                Benchmark.consume(Self.set.insert(7))
                Benchmark.consume(Self.set.remove(at: 1))
            }
        }

        @Test
        func `Indexed remove in by hand`() {
            Self.record("__HashIndexed.remove(in:)", expected: 0) {
                Benchmark.consume(Self.set.insert(7))
                Self.set.remove(in: 1..<2)
            }
        }

        @Test
        func `Indexed remove all where by hand`() {
            Self.record("__HashIndexed.removeAll(where:)", expected: 0) {
                Benchmark.consume(Self.set.insert(7))
                Self.set.removeAll { $0 == 7 }
            }
        }

        @Test
        func `Indexed replace at by hand`() {
            Self.record("__HashIndexed.replace(at:with:)", expected: 0) {
                Benchmark.consume(Self.set.insert(7))
                Benchmark.consume(Self.set.replace(at: 1, with: 7))
                Benchmark.consume(Self.set.remove(7))
            }
        }

        @Test
        func `Indexed swap by hand`() {
            Self.record("__HashIndexed.swap(at:with:)", expected: 0) {
                Benchmark.consume(Self.set.insert(7))
                Self.set.swap(at: 0, with: 1)
                Benchmark.consume(Self.set.remove(7))
            }
        }

        @Test
        func `Indexed swap at by hand`() {
            Self.record("__HashIndexed.swapAt(_:_:)", expected: 0) {
                Benchmark.consume(Self.set.insert(7))
                Self.set.swapAt(0, 1)
                Benchmark.consume(Self.set.remove(7))
            }
        }

        @Test
        func `Indexed move to by hand`() {
            Self.record("__HashIndexed.move(at:to:)", expected: 0) {
                Benchmark.consume(Self.set.insert(7))
                Self.set.move(at: 1, to: 0)
                Benchmark.consume(Self.set.remove(7))
            }
        }

        @Test
        func `Indexed reverse by hand`() {
            Self.record("__HashIndexed.reverse()", expected: 0) {
                Benchmark.consume(Self.set.insert(7))
                Self.set.reverse()
                Benchmark.consume(Self.set.remove(7))
            }
        }

        @Test
        func `Indexed shuffle by hand`() {
            Self.record("__HashIndexed.shuffle(using:)", expected: 0) {
                Benchmark.consume(Self.set.insert(7))
                var generator = SystemRandomNumberGenerator()
                Self.set.shuffle(using: &generator)
                Benchmark.consume(Self.set.remove(7))
            }
        }

        @Test
        func `Indexed partition by hand`() {
            Self.record("__HashIndexed.partition(by:)", expected: 0) {
                Benchmark.consume(Self.set.insert(7))
                Benchmark.consume(Self.set.partition { $0 == 1 })
                Benchmark.consume(Self.set.remove(7))
            }
        }

        @Test
        func `Indexed sort by hand`() {
            Self.record("__HashIndexed.sort()", expected: 1) {
                Benchmark.consume(Self.set.insert(7))
                Self.set.sort()
                Benchmark.consume(Self.set.remove(7))
            }
        }

        @Test
        func `Indexed sort by by hand`() {
            Self.record("__HashIndexed.sort(by:)", expected: 1) {
                Benchmark.consume(Self.set.insert(7))
                Self.set.sort { $0 > $1 }
                Benchmark.consume(Self.set.remove(7))
            }
        }

        @Test
        func `Indexed position matching by hand`() {
            Self.record("__HashIndexed.position(matching:context:equals:)", expected: 0) {
                Benchmark.consume(
                    Self.set.position(matching: Hash.Value(_unchecked: 1.hashValue), context: 1) { $0 == $1 }
                )
            }
        }

        @Test
        func `Indexed remove matching by hand`() {
            Self.record("__HashIndexed.remove(matching:context:equals:)", expected: 0) {
                Benchmark.consume(Self.set.insert(7))
                Benchmark.consume(Self.set.remove(matching: Self.seven, context: 7) { $0 == $1 })
            }
        }

        @Test
        func `Indexed initialize by hand`() {
            Self.record("__HashIndexed.initialize(at:to:)", expected: 0) {
                Self.set.initialize(at: 1, to: 7)
                Benchmark.consume(Self.set.move(at: 1))
            }
        }

        @Test
        func `Indexed move by hand`() {
            Self.record("__HashIndexed.move(at:)", expected: 0) {
                Self.set.initialize(at: 1, to: 7)
                Benchmark.consume(Self.set.move(at: 1))
            }
        }

        @Test
        func `Indexed remove all by hand`() {
            Self.record("__HashIndexed.removeAll()", expected: 4) {
                var made = Indexed(minimumCapacity: 4)
                _ = made.insert(1)
                made.removeAll()
                Benchmark.consume(made.count)
            }
        }

        @Test
        func `Indexed remove all capacity by hand`() {
            Self.record("__HashIndexed.removeAll(capacity:)", expected: 4) {
                var made = Indexed(minimumCapacity: 4)
                _ = made.insert(1)
                made.removeAll(capacity: .kept)
                Benchmark.consume(made.count)
            }
        }

        @Test
        func `Indexed clone by hand`() {
            Self.record("__HashIndexed.clone()", expected: 4) {
                let made = Self.set.clone()
                Benchmark.consume(made.count)
            }
        }

        @Test
        func `Indexed shared init by hand`() {
            Self.record(
                "__BufferShared.init(_: Hash.Indexed<Buffer<Storage<Memory.Allocator<Resource>>.Contiguous<Element>>.Linear>)",
                expected: 5
            ) {
                let made = Buffer<Indexed>.Shared(Indexed(minimumCapacity: 4))
                Benchmark.consume(made.count)
            }
        }
    }
#endif
