import Buffer
import Buffer_Linear
import Cardinal
import Hash_Table
import Hash_Table_Indexed
import Hash_Table_Test_Support
import Index
import Memory
import Memory_Small
import Ordinal
import Ownership
import Storage
import Tagged
import Testing

private typealias DenseStorage<E: ~Copyable> =
    Storage<Memory.Allocator<Memory.Small<0>>>.Contiguous<E>

private typealias DenseColumn<E: ~Copyable> = Buffer<DenseStorage<E>>.Linear
private typealias OrderedColumn<E: Swift::Hashable & ~Copyable> = Hash.Indexed<DenseColumn<E>>

private func typedHash<T: Swift::Hashable & ~Copyable>(_ value: borrowing T) -> Hash.Value {
    Hash.Value(_unchecked: value.hashValue)
}

enum `Hash.Table Tests` {}

extension `Hash.Table Tests` {
    @Suite
    struct `Hash Table Engine Tests` {

        @Test
        func `insert, position, duplicate rejection`() {
            var table = Hash.Table<Int>(minimumCapacity: Tagged<Int, Cardinal>(_unchecked: Cardinal(8)))
            let inserted = table.insert(position: 0, hashValue: typedHash((42)), equals: { _ in false })
            #expect(inserted)
            let found = table.position(forHash: typedHash((42)), equals: { $0 == 0 })
            #expect(found == 0)
            let duplicate = table.insert(position: 1, hashValue: typedHash((42)), equals: { $0 == 0 })
            #expect(!duplicate)
            let n = table.count
            #expect(n == Tagged<Int, Cardinal>.one)
        }

        @Test
        func `backward shift keeps collision chains findable after removal`() {
            var table = Hash.Table<Int>(minimumCapacity: Tagged<Int, Cardinal>(_unchecked: Cardinal(8)))

            let h = typedHash((7))
            table.insert(position: 0, hashValue: h, equals: { _ in false })
            table.insert(position: 1, hashValue: h, equals: { _ in false })
            table.insert(position: 2, hashValue: h, equals: { _ in false })

            let removed = table.remove(hashValue: h, equals: { $0 == 0 })
            #expect(removed == 0)
            let p1 = table.position(forHash: h, equals: { $0 == 1 })
            let p2 = table.position(forHash: h, equals: { $0 == 2 })
            #expect(p1 == 1)
            #expect(p2 == 2)
            let n = table.count
            #expect(n == Tagged<Int, Cardinal>(_unchecked: Cardinal(2)))

            _ = table.remove(hashValue: h, equals: { $0 == 1 })
            let p2b = table.position(forHash: h, equals: { $0 == 2 })
            #expect(p2b == 2)
        }

        @Test
        func `growth rehashes and re-seeds; entries stay findable`() {
            var table = Hash.Table<Int>(minimumCapacity: Tagged<Int, Cardinal>(_unchecked: Cardinal(2)))
            var i = 0
            while i < 64 {
                table.insert(
                    position: Index<Int>(_unchecked: Ordinal(UInt(i))),
                    hashValue: typedHash(i),
                    equals: { _ in false }
                )
                i += 1
            }
            let n = table.count
            #expect(n == Tagged<Int, Cardinal>(_unchecked: Cardinal(64)))
            var missing = 0
            i = 0
            while i < 64 {
                let expected = Index<Int>(_unchecked: Ordinal(UInt(i)))
                if table.position(forHash: typedHash(i), equals: { $0 == expected }) != expected {
                    missing += 1
                }
                i += 1
            }
            #expect(missing == 0)
        }

        @Test
        func `clone preserves seed and layout; the copies diverge independently`() {
            var table = Hash.Table<Int>(minimumCapacity: Tagged<Int, Cardinal>(_unchecked: Cardinal(8)))
            table.insert(position: 0, hashValue: typedHash((1)), equals: { _ in false })
            table.insert(position: 1, hashValue: typedHash((2)), equals: { _ in false })
            var copy = table.clone()
            let inBoth =
                (table.position(forHash: typedHash((1)), equals: { $0 == 0 }) == 0)
                && (copy.position(forHash: typedHash((1)), equals: { $0 == 0 }) == 0)
            #expect(inBoth)
            _ = copy.remove(hashValue: typedHash((1)), equals: { $0 == 0 })
            let stillInOriginal = table.position(forHash: typedHash((1)), equals: { $0 == 0 })
            #expect(stillInOriginal == 0)
            let goneInCopy = copy.position(forHash: typedHash((1)), equals: { $0 == 0 })
            #expect(goneInCopy == nil)
        }

        @Test
        func
            `a collision cluster wrapping the table end: backward shift repairs wrapped-edge, head, and middle removes`()
        {
            var table = Hash.Table<Int>(minimumCapacity: .one)

            let seed = table._seed
            let raw = (seed ^ 13) != 0 ? (seed ^ 13) : (seed ^ 21)
            let h = Hash.Value(_unchecked: raw)

            for position in (0..<5) {
                let inserted = table.insert(
                    position: Index<Int>(_unchecked: Ordinal(UInt(position))),
                    hashValue: h,
                    equals: { _ in false }
                )
                #expect(inserted)
            }
            expectWrappedCluster(table, from: 5, holding: [0, 1, 2, 3, 4], rawHash: raw)

            let atEdge = table.remove(hashValue: h, equals: { $0 == 3 })
            #expect(atEdge == 3)
            expectWrappedCluster(table, from: 5, holding: [0, 1, 2, 4], rawHash: raw)

            let atHead = table.remove(hashValue: h, equals: { $0 == 0 })
            #expect(atHead == 0)
            expectWrappedCluster(table, from: 5, holding: [1, 2, 4], rawHash: raw)

            let atMiddle = table.remove(hashValue: h, equals: { $0 == 2 })
            #expect(atMiddle == 2)
            expectWrappedCluster(table, from: 5, holding: [1, 4], rawHash: raw)

            let ghostHead = table.position(forHash: h, equals: { $0 == 0 })
            let ghostEdge = table.position(forHash: h, equals: { $0 == 3 })
            #expect(ghostHead == nil)
            #expect(ghostEdge == nil)
        }
    }
}

private func expectWrappedCluster(
    _ table: borrowing Hash.Table<Int>,
    from start: Int,
    holding positions: [Int],
    rawHash: Int
) {
    let capacity = 8
    var expectedPosition: [Int: Int] = [:]
    for (offset, position) in positions.enumerated() {
        expectedPosition[(start + offset) % capacity] = position
    }

    let count = table.count
    #expect(count == Tagged<Int, Cardinal>(UInt(positions.count)))

    var bucketRaw = 0
    let end = Int(bitPattern: table.capacity)
    while bucketRaw < end {
        let bucket = Hash.Table<Int>.Bucket.Position(
            _unchecked: Ordinal(UInt(bucketRaw))
        )
        let stored = table[hash: bucket]
        if let position = expectedPosition[bucketRaw] {

            #expect(stored == rawHash)
            let held = table[position: bucket]
            let expected = Index<Int>(_unchecked: Ordinal(UInt(position)))
            #expect(held == expected)
            let back = table[bucketOfRank: held]
            let backPointerRoundTrips = back == bucket
            #expect(backPointerRoundTrips)
        } else {
            #expect(stored == Hash.Table<Int>.empty)
        }
        bucketRaw += 1
    }
    #expect(bucketRaw == capacity)

    for position in positions {
        let expected = Index<Int>(_unchecked: Ordinal(UInt(position)))
        let found = table.position(
            forHash: Hash.Value(_unchecked: rawHash),
            equals: { $0 == expected }
        )
        #expect(found == expected)
    }
}

extension `Hash.Table Tests` {
    @Suite
    struct `Hash Indexed Law Tests` {

        @Test
        func `the index-coherence laws hold through inserts and removals`() {
            var column = OrderedColumn<Int>(minimumCapacity: Tagged<Int, Cardinal>(_unchecked: Cardinal(4)))
            var i = 0
            while i < 20 {
                column.insert(i * 7)
                i += 1
            }
            _ = column.remove(7 * 3)
            _ = column.remove(7 * 11)
            _ = column.remove(7 * 0)
            let violations = Hash.Coherence.violations(column)
            #expect(violations.isEmpty, "\(violations)")
        }
    }
}

extension `Hash.Table Tests` {
    @Suite(.serialized)
    struct `Hash Indexed Tests` {

        @Test
        func `removing the only member clears lookup state`() {
            var column = OrderedColumn<Int>(minimumCapacity: Tagged<Int, Cardinal>(_unchecked: Cardinal(4)))
            column.insert(7)
            let removed = column.remove(7)
            #expect(removed == 7)
            let tableEmpty = column.indices.isEmpty
            #expect(tableEmpty)
            let position = column.position(of: 7)
            #expect(position == nil)
            let contains = column.contains(7)
            #expect(!contains)
        }

        @Test
        func `insert, contains, duplicate hand-back, counts`() {
            var column = OrderedColumn<Int>(minimumCapacity: Tagged<Int, Cardinal>(_unchecked: Cardinal(4)))
            let first = column.insert(10)
            #expect(first == nil)
            let dup = column.insert(10)
            #expect(dup == 10)
            column.insert(20)
            let has10 = column.contains(10)
            let has30 = column.contains(30)
            #expect(has10)
            #expect(!has30)
            let n = column.count
            #expect(n == Tagged<Int, Cardinal>(_unchecked: Cardinal(2)))
        }

        @Test
        func `removal preserves insertion order and stays coherent past growth`() {
            var column = OrderedColumn<Int>(minimumCapacity: Tagged<Int, Cardinal>(_unchecked: Cardinal(2)))
            var i = 0
            while i < 12 {
                column.insert(i)
                i += 1
            }
            let removed = column.remove(5)
            #expect(removed == 5)
            let absent = column.remove(5)
            #expect(absent == nil)
            var seen: [Int] = []
            column.forEach({ seen.append($0) })
            #expect(seen == [0, 1, 2, 3, 4, 6, 7, 8, 9, 10, 11])
            let coherent = Hash.Coherence.violations(column)
            #expect(coherent.isEmpty, "\(coherent)")
        }

        @Test
        func `interior removal rides the seam lawfully: sixteen inserts, then remove 9 and remove 0`() {
            var column = OrderedColumn<Int>(minimumCapacity: Tagged<Int, Cardinal>(_unchecked: Cardinal(4)))
            var i = 0
            while i < 16 {
                column.insert(i)
                i += 1
            }
            let nine = column.remove(9)
            #expect(nine == 9)
            let zero = column.remove(0)
            #expect(zero == 0)
            var seen: [Int] = []
            column.forEach({ seen.append($0) })
            #expect(seen == [1, 2, 3, 4, 5, 6, 7, 8, 10, 11, 12, 13, 14, 15])
            let n = column.count
            #expect(n == Tagged<Int, Cardinal>(_unchecked: Cardinal(14)))
            let violations = Hash.Coherence.violations(column)
            #expect(violations.isEmpty, "\(violations)")

            let hasNine = column.contains(9)
            let hasZero = column.contains(0)
            #expect(!hasNine)
            #expect(!hasZero)
            for survivor in seen {
                let found = column.contains(survivor)
                #expect(found, "survivor \(survivor) went missing")
            }
        }

        @Test
        func `draining a sixteen-element column in any order preserves insertion order and coherence`() {
            var start = 0
            while start < 16 {
                var stride = 1
                while stride <= 5 {
                    var column = OrderedColumn<Int>(minimumCapacity: Tagged<Int, Cardinal>(_unchecked: Cardinal(4)))
                    var expected: [Int] = []
                    var i = 0
                    while i < 16 {
                        column.insert(i * 7)
                        expected.append(i * 7)
                        i += 1
                    }
                    var cursor = start
                    while !expected.isEmpty {
                        let slot = cursor % expected.count
                        let victim = expected.remove(at: slot)
                        let removed = column.remove(victim)
                        #expect(removed == victim, "start \(start), stride \(stride), victim \(victim)")
                        var seen: [Int] = []
                        column.forEach({ seen.append($0) })
                        #expect(seen == expected, "start \(start), stride \(stride), victim \(victim)")
                        let violations = Hash.Coherence.violations(column)
                        #expect(
                            violations.isEmpty,
                            "start \(start), stride \(stride), victim \(victim): \(violations)"
                        )
                        let stillThere = column.contains(victim)
                        #expect(!stillThere, "start \(start), stride \(stride), victim \(victim)")
                        cursor += stride
                    }
                    let empty = column.isEmpty
                    #expect(empty)
                    stride += 1
                }
                start += 1
            }
        }

        @Test
        func `removeAll empties both planes; reuse works`() {
            var column = OrderedColumn<Int>(minimumCapacity: Tagged<Int, Cardinal>(_unchecked: Cardinal(4)))
            column.insert(1)
            column.insert(2)
            column.removeAll()
            let isEmpty = column.isEmpty
            #expect(isEmpty)
            let gone = column.contains(1)
            #expect(!gone)
            column.insert(3)
            let has3 = column.contains(3)
            #expect(has3)
        }

        @Test
        func `clone detaches both planes`() {
            var column = OrderedColumn<Int>(minimumCapacity: Tagged<Int, Cardinal>(_unchecked: Cardinal(4)))
            column.insert(1)
            column.insert(2)
            var copy = column.clone()
            _ = copy.remove(1)
            let mineHas = column.contains(1)
            let theirsHas = copy.contains(1)
            #expect(mineHas)
            #expect(!theirsHas)
            let coherentMine = Hash.Coherence.violations(column)
            let coherentTheirs = Hash.Coherence.violations(copy)
            #expect(coherentMine.isEmpty && coherentTheirs.isEmpty)
        }
    }
}

extension `Hash.Table Tests` {
    @Suite
    struct `Hash Indexed Uniqueness Tests` {

        @Test
        func `a subscript write to a fresh value re-indexes the member`() {
            var column = OrderedColumn<Int>(minimumCapacity: Tagged<Int, Cardinal>(_unchecked: Cardinal(4)))
            column.insert(10)
            column.insert(20)
            column.insert(30)
            column[Index<Int>(_unchecked: Ordinal(1))] = 99
            #expect(column.position(of: 99) == Index<Int>(_unchecked: Ordinal(1)))
            #expect(column.position(of: 20) == nil)
            let violations = Hash.Coherence.violations(column)
            #expect(violations.isEmpty, "\(violations)")
        }

        @Test(.timeLimit(.minutes(1)))
        func `a subscript write equal to another member is refused`() async {
            await #expect(processExitsWith: .failure) {
                var column = OrderedColumn<Int>(minimumCapacity: Tagged<Int, Cardinal>(_unchecked: Cardinal(4)))
                column.insert(10)
                column.insert(20)
                column[Index<Int>(_unchecked: Ordinal(1))] = 10
            }
        }

        @Test
        func `composing over a non-empty dense store indexes its members`() {
            var dense = DenseColumn<Int>(minimumCapacity: Tagged<Int, Cardinal>(_unchecked: Cardinal(4)))
            dense.append(10)
            dense.append(20)
            dense.append(30)
            let count = dense.count
            let column = OrderedColumn<Int>(elements: dense, count: count)
            #expect(column.count == Tagged<Int, Cardinal>(_unchecked: Cardinal(3)))
            #expect(column.position(of: 10) == Index<Int>(_unchecked: Ordinal(0)))
            #expect(column.position(of: 30) == Index<Int>(_unchecked: Ordinal(2)))
            let violations = Hash.Coherence.violations(column)
            #expect(violations.isEmpty, "\(violations)")
        }

        @Test
        func `composing over a dense store finds each member whose hash collides, and keeps the store's capacity`() {
            var dense = DenseColumn<Colliding>(minimumCapacity: Tagged<Colliding, Cardinal>(_unchecked: Cardinal(4)))
            for id in 0..<3 { dense.append(Colliding(id: id)) }
            let capacity = dense.capacity
            let count = dense.count
            let column = OrderedColumn<Colliding>(elements: dense, count: count)
            #expect(column.capacity == capacity)
            for id in 0..<3 {
                #expect(column.position(of: Colliding(id: id)) == Index<Colliding>(_unchecked: Ordinal(UInt(id))))
            }
            #expect(column.position(of: Colliding(id: 3)) == nil)
            #expect(Hash.Coherence.violations(column).isEmpty)
        }

        @Test(.timeLimit(.minutes(1)))
        func `composing over a dense store that holds a member twice is refused`() async {
            await #expect(processExitsWith: .failure) {
                var dense = DenseColumn<Int>(minimumCapacity: Tagged<Int, Cardinal>(_unchecked: Cardinal(4)))
                dense.append(10)
                dense.append(10)
                let count = dense.count
                _ = OrderedColumn<Int>(elements: dense, count: count)
            }
        }
    }
}

extension `Hash.Table Tests` {
    @Suite
    struct `Hash Indexed Teardown Tests` {

        @Test
        func `move-only members insert, resolve, remove, and tear down exactly once`() {
            let probe = HashProbe()
            do {
                var column = OrderedColumn<HashItem>(
                    minimumCapacity: Tagged<HashItem, Cardinal>(_unchecked: Cardinal(4))
                )
                column.insert(HashItem(1, probe))
                column.insert(HashItem(2, probe))
                column.insert(HashItem(3, probe))
                let hasTwo = column.contains(HashItem(2, probe))
                #expect(hasTwo)
                if let removed: HashItem = column.remove(HashItem(2, probe)) {
                    let id = removed.id
                    #expect(id == 2)
                } else {
                    Issue.record("expected the removed member")
                }
                let mid = probe.destroyed

                #expect(mid.contains(2))
            }
            let all = probe.destroyed
            let ones = all.filter { $0 == 1 }.count
            let threes = all.filter { $0 == 3 }.count
            #expect(ones == 1)
            #expect(threes == 1)
        }
    }
}

private struct Colliding: Swift::Hashable {
    let id: Int

    func hash(into hasher: inout Hasher) {}
}

private struct HashItem: ~Copyable {
    let id: Int
    let probe: HashProbe

    init(_ id: Int, _ probe: HashProbe) {
        self.id = id
        self.probe = probe
    }

    deinit { probe.destroyed.append(id) }
}

extension HashItem: Swift::Hashable {
    borrowing func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }

    static func == (lhs: borrowing HashItem, rhs: borrowing HashItem) -> Bool {
        lhs.id == rhs.id
    }
}

private final class HashProbe {
    var destroyed: [Int] = []
}

extension `Hash.Table Tests` {
    @Suite
    struct `Hash Table Clone Tests` {

        @Test
        func `a clone of a grown column holds every member in order, and removing from it leaves the original whole`() {
            var column = OrderedColumn<Int>(minimumCapacity: .zero)
            for member in (0..<200) {
                column.insert(member * 3)
            }

            var copy = column.clone()

            var copied: [Int] = []
            copy.forEach({ copied.append($0) })
            #expect(copied == (0..<200).map { $0 * 3 })
            let coherentCopy = Hash.Coherence.violations(copy)
            #expect(coherentCopy.isEmpty, "\(coherentCopy)")

            for member in stride(from: 0, to: 200, by: 2) {
                _ = copy.remove(member * 3)
            }

            var kept: [Int] = []
            copy.forEach({ kept.append($0) })
            #expect(kept == stride(from: 1, to: 200, by: 2).map { $0 * 3 })
            let coherentCopyAfterRemoval = Hash.Coherence.violations(copy)
            #expect(coherentCopyAfterRemoval.isEmpty, "\(coherentCopyAfterRemoval)")
            var original: [Int] = []
            column.forEach({ original.append($0) })
            #expect(original == (0..<200).map { $0 * 3 })
            let coherentOriginal = Hash.Coherence.violations(column)
            #expect(coherentOriginal.isEmpty, "\(coherentOriginal)")
        }

        @Test
        func `the bucket count is the least power of two that keeps the requested members under seven tenths full`() {
            let forOne = Hash.Table<Int>(minimumCapacity: .one).capacity
            let forAHundred = Hash.Table<Int>(minimumCapacity: Tagged<Int, Cardinal>(_unchecked: Cardinal(100))).capacity
            #expect(forOne == Tagged<Hash.Table<Int>.Bucket, Cardinal>(_unchecked: Cardinal(8)))
            #expect(forAHundred == Tagged<Hash.Table<Int>.Bucket, Cardinal>(_unchecked: Cardinal(256)))
        }

        @Test
        func `a clone of an empty table is empty and takes members`() {
            let table = Hash.Table<Int>(minimumCapacity: .zero)

            var copy = table.clone()

            let isEmpty = copy.isEmpty
            #expect(isEmpty)
            #expect(copy.capacity == table.capacity)
            let inserted = copy.insert(position: 0, hashValue: typedHash((7)), equals: { _ in false })
            #expect(inserted)
            let found = copy.position(forHash: typedHash((7)), equals: { $0 == 0 })
            #expect(found == 0)
            let originalIsEmpty = table.isEmpty
            #expect(originalIsEmpty)
        }
    }
}
extension `Hash.Table Tests` {
    @Suite
    struct `Hash Table Without Buckets Tests` {

        @Test
        func `a table made for no members has no buckets until its first insert gives it eight`() {
            var table = Hash.Table<Int>(minimumCapacity: .zero)
            #expect(table.capacity == .zero)

            let inserted = table.insert(position: 0, hashValue: typedHash((42)), equals: { _ in false })

            #expect(inserted)
            #expect(table.capacity == Tagged<Hash.Table<Int>.Bucket, Cardinal>(_unchecked: Cardinal(8)))
            let found = table.position(forHash: typedHash((42)), equals: { $0 == 0 })
            #expect(found == 0)
            #expect(table.count == .one)
        }

        @Test
        func `every lookup in a table without buckets finds nothing`() {
            let table = Hash.Table<Int>(minimumCapacity: .zero)
            let hash = typedHash((42))

            let position = table.position(forHash: hash, equals: { _ in true })
            let positionWithContext = table.position(forHash: hash, context: 0) { _, _ in true }
            let bucket = table.index(forHash: hash, equals: { _ in true })
            let contains = table.contains(hashValue: hash, equals: { _ in true })
            let containsWithContext = table.contains(forHash: hash, context: 0) { _, _ in true }

            #expect(position == nil)
            #expect(positionWithContext == nil)
            #expect(bucket == nil)
            #expect(!contains)
            #expect(!containsWithContext)
            #expect(table.capacity == .zero)
        }

        @Test
        func `removing from a table without buckets removes nothing`() {
            var table = Hash.Table<Int>(minimumCapacity: .zero)
            let hash = typedHash((42))

            let removed = table.remove(hashValue: hash, equals: { _ in true })
            let removedWithContext = table.remove(hashValue: hash, context: 0) { _, _ in true }

            #expect(removed == nil)
            #expect(removedWithContext == nil)
            #expect(table.capacity == .zero)
            let isEmpty = table.isEmpty
            #expect(isEmpty)
        }

        @Test
        func `the unchecked insert gives a table without buckets its first eight`() {
            var table = Hash.Table<Int>(minimumCapacity: .zero)

            table.insert(_unchecked: (), position: 0, hashValue: typedHash((5)))

            #expect(table.capacity == Tagged<Hash.Table<Int>.Bucket, Cardinal>(_unchecked: Cardinal(8)))
            let found = table.position(forHash: typedHash((5)), equals: { $0 == 0 })
            #expect(found == 0)
        }

        @Test
        func `the insert that takes a context gives a table without buckets its first eight`() {
            var table = Hash.Table<Int>(minimumCapacity: .zero)

            let inserted = table.insert(position: 0, hashValue: typedHash((5)), context: 0) { _, _ in false }

            #expect(inserted)
            #expect(table.capacity == Tagged<Hash.Table<Int>.Bucket, Cardinal>(_unchecked: Cardinal(8)))
        }

        @Test
        func `removing all without keeping capacity gives the buckets back, and the table takes members again`() {
            var table = Hash.Table<Int>(minimumCapacity: Tagged<Int, Cardinal>(_unchecked: Cardinal(100)))
            for member in (0..<50) {
                table.insert(_unchecked: (), position: Index<Int>(_unchecked: Ordinal(UInt(member))), hashValue: typedHash(member))
            }

            table.removeAll(capacity: .released)

            #expect(table.capacity == .zero)
            let isEmpty = table.isEmpty
            #expect(isEmpty)
            let gone = table.position(forHash: typedHash((7)), equals: { _ in true })
            #expect(gone == nil)
            table.insert(_unchecked: (), position: 0, hashValue: typedHash((7)))
            let found = table.position(forHash: typedHash((7)), equals: { $0 == 0 })
            #expect(found == 0)
        }

        @Test
        func `removing all while keeping capacity leaves a table without buckets as it was`() {
            var table = Hash.Table<Int>(minimumCapacity: .zero)

            table.removeAll(capacity: .kept)

            #expect(table.capacity == .zero)
            let visited = table.count
            #expect(visited == .zero)
        }

        @Test
        func `a column made empty takes two hundred members in order and stays coherent`() {
            var column = OrderedColumn<Int>(minimumCapacity: .zero)
            let absent = column.contains(3)
            #expect(!absent)
            let removed = column.remove(3)
            #expect(removed == nil)

            for member in (0..<200) {
                column.insert(member * 3)
            }

            var members: [Int] = []
            column.forEach({ members.append($0) })
            #expect(members == (0..<200).map { $0 * 3 })
            let violations = Hash.Coherence.violations(column)
            #expect(violations.isEmpty, "\(violations)")
        }
    }
}
