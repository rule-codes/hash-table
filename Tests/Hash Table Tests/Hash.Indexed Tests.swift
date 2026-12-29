import Buffer
import Buffer_Linear
import Buffer_Sharing
import Buffer_Test_Support
import Cardinal
import Hash_Table
import Hash_Table_Indexed
import Hash_Table_Test_Support
import Index
import Memory
import Memory_Small
import Ordinal
import Storage
import Tagged
import Testing

private typealias Column<E: Swift::Hashable & ~Copyable> =
    Hash.Indexed<Buffer<Storage<Memory.Allocator<Memory.Small<0>>>.Contiguous<E>>.Linear>

private struct Key: Swift::Hashable, Swift::Comparable {
    let id: Int
    let group: Int
    var note = 0

    func hash(into hasher: inout Hasher) { hasher.combine(group) }

    static func == (lhs: Key, rhs: Key) -> Bool { lhs.id == rhs.id }

    static func < (lhs: Key, rhs: Key) -> Bool { lhs.id < rhs.id }
}

private struct Token: ~Copyable, Swift::Hashable {
    let id: Int
    let census: Model.Census
    let serial: Ordinal

    init(_ id: Int, _ census: Model.Census) {
        self.id = id
        self.census = census
        self.serial = census.mint()
    }

    deinit { census.record(death: serial) }

    static func == (lhs: borrowing Token, rhs: borrowing Token) -> Bool { lhs.id == rhs.id }

    borrowing func hash(into hasher: inout Hasher) { hasher.combine(id / 3) }
}

@safe
private struct Handle: ~Copyable, Swift::Hashable {
    let id: Int
    let closed: UnsafeMutablePointer<Int>

    deinit { unsafe closed.pointee += 1 }

    static func == (lhs: borrowing Handle, rhs: borrowing Handle) -> Bool { lhs.id == rhs.id }

    borrowing func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

private struct Generator: RandomNumberGenerator {
    var random: Model.Random

    mutating func next() -> UInt64 { random.next() }

    mutating func below(_ bound: Int) -> Int { Int.random(in: 0..<bound, using: &self) }
}

private func slot<E: ~Copyable & ~Escapable>(_ number: Int) -> Index<E> {
    Index<E>(_unchecked: Ordinal(UInt(number)))
}

private func notes(_ column: borrowing Column<Key>) -> [[Int]] {
    var found: [[Int]] = []
    column.forEach { found.append([$0.id, $0.note]) }
    return found
}

private func column(of ids: Swift::Range<Int>, collisions: Int = 1) -> Column<Key> {
    var made = Column<Key>(minimumCapacity: .init(clamping: Tagged<Key, Cardinal>(UInt(ids.count))))
    for id in ids { made.insert(Key(id: id, group: id / collisions)) }
    return made
}

private enum Operation: CaseIterable {
    case insert, insertHeld, insertPastEnd, remove, removeRange, removeWhere
    case swap, move, sort, sortBy, reverse, shuffle, partition, replace
}

private struct Stream: ~Copyable {
    var column = Column<Key>()
    var model: [Key] = []
    var generator: Generator
    var next = 0
    let collisions: Int
}

extension Stream {
    mutating func fresh() -> Key {
        defer { next += 1 }
        return Key(id: next, group: next / collisions)
    }

    mutating func apply(_ operation: Operation) -> Bool {
        let place = generator.below(model.count + 1)
        let first = generator.below(max(model.count, 1))
        let second = generator.below(max(model.count, 1))
        switch operation {
        case .insert:
            let key = fresh()
            model.insert(key, at: place)
            return column.insert(key, at: slot(place)) == nil

        case .insertPastEnd:
            let key = fresh()
            model.append(key)
            return column.insert(key, at: slot(model.count + 5)) == nil

        case .insertHeld:
            guard !model.isEmpty else { return true }
            var key = model[first]
            key.note = -1
            return column.insert(key, at: slot(place))?.note == -1

        case .remove:
            guard !model.isEmpty else { return true }
            return column.remove(at: slot(first)) == model.remove(at: first)

        case .removeRange:
            let bounds = min(first, place)..<min(max(first, place), min(first, place) + 6)
            guard column.remove(in: slot(bounds.lowerBound)..<slot(bounds.upperBound)) else { return false }
            model.removeSubrange(bounds)

        case .removeWhere:
            let remainder = generator.below(7)
            column.removeAll { $0.id % 7 == remainder }
            model.removeAll { $0.id % 7 == remainder }

        case .swap:
            guard !model.isEmpty else { return true }
            guard column.swap(at: slot(first), with: slot(second)) else { return false }
            model.swapAt(first, second)

        case .move:
            guard !model.isEmpty else { return true }
            guard column.move(at: slot(first), to: slot(second)) else { return false }
            model.insert(model.remove(at: first), at: second)

        case .sort:
            column.sort()
            model.sort()

        case .sortBy:
            column.sort { ($0.id % 5, $0.id) > ($1.id % 5, $1.id) }
            model.sort { ($0.id % 5, $0.id) > ($1.id % 5, $1.id) }

        case .reverse:
            column.reverse()
            model.reverse()

        case .shuffle:
            var twin = column.clone()
            var same = generator
            column.shuffle(using: &generator)
            twin.shuffle(using: &same)
            guard notes(twin) == notes(column) else { return false }
            return adopt(from: 0)

        case .partition:
            let pivot = column.partition { $0.id % 3 == 0 }
            let kept = model.filter { $0.id % 3 != 0 }
            model = kept + model.filter { $0.id % 3 == 0 }
            return pivot == slot(kept.count) && adopt(from: kept.count)

        case .replace:
            guard !model.isEmpty else { return true }
            let old = model[first]
            model[first].note += 1
            return column.replace(at: slot(first), with: model[first])?.note == old.note
        }
        return true
    }

    mutating func adopt(from start: Int) -> Bool {
        var order: [Key] = []
        column.forEach { order.append($0) }
        guard order.count == model.count, order[start...].sorted() == model[start...].sorted() else { return false }
        model.replaceSubrange(start..., with: order[start...])
        return true
    }

    func findings() -> [String] {
        var found = Hash.Coherence.violations(column)
        if notes(column) != model.map({ [$0.id, $0.note] }) {
            found.append("column \(notes(column)), model \(model)")
        }
        for (offset, key) in model.enumerated() where column.position(of: key) != slot(offset) {
            found.append("id \(key.id) is not found at \(offset)")
        }
        if column.contains(Key(id: next, group: next / collisions)) {
            found.append("id \(next) was never inserted and is found")
        }
        return found
    }
}

@Suite
struct `Hash.Indexed Tests` {

    @Test(arguments: Model.seeds(default: [0x5EED_0001, 0xC0FF_EE42, 0xDECA_DE77]), [1, 4, 1_000_000])
    func `every edit by position agrees with an array, and every key is found after it`(
        seed: UInt64,
        collisions: Int
    ) {
        var stream = Stream(generator: Generator(random: Model.Random(seed: seed)), collisions: collisions)
        for step in 0..<200 {
            let drawn = stream.generator.below(Operation.allCases.count * 2)
            let operation = drawn < Operation.allCases.count ? Operation.allCases[drawn] : .insert
            let agrees = stream.apply(operation)
            let findings = stream.findings()
            #expect(agrees && findings.isEmpty, "step \(step), \(operation): \(findings)")
            guard agrees, findings.isEmpty else { return }
        }
    }

    @Test
    func `the span holds the keys in their positions`() {
        var held = column(of: 0..<10)
        let swapped = held.swap(at: slot(0), with: slot(9))
        #expect(swapped)
        let ids = held.withSpan { span in
            var ids: [Int] = []
            for index in span.indices { ids.append(span[index].id) }
            return ids
        }
        #expect(ids == [9, 1, 2, 3, 4, 5, 6, 7, 8, 0])
    }

    @Test
    func `the column's own span shows the same members`() {
        let held = column(of: 3..<6)
        let span = held.span
        #expect(span.count == 3)
        #expect(span[0].id == 3)
        #expect(span[2].id == 5)
    }

    @Test
    func `shuffling brings three members into every one of their six orders`() {
        var generator = Generator(random: Model.Random(seed: 3))
        var orders: Swift::Set<[Int]> = []
        for _ in 0..<200 {
            var made = column(of: 0..<3)
            made.shuffle(using: &generator)
            orders.insert(notes(made).map { $0[0] })
        }
        #expect(orders.count == 6)
    }

    @Test
    func `reserving a capacity keeps each key at its position and never shrinks`() {
        var held = column(of: 0..<10)
        held.reserve(minimum: .init(clamping: Tagged<Key, Cardinal>(100)))
        #expect(held.capacity >= Tagged<Key, Cardinal>(100))
        #expect(held.count == Tagged<Key, Cardinal>(10))
        #expect(held.position(of: Key(id: 7, group: 7)) == slot(7))
        let capacity = held.capacity
        held.reserve(minimum: .init(clamping: Tagged<Key, Cardinal>(1)))
        #expect(held.capacity == capacity)
    }

    @Test
    func `an insert in place makes no new table and no new store while capacity is left`() {
        var made = Column<Key>(minimumCapacity: .init(clamping: 32))
        made.insert(Key(id: 0, group: 0))
        let seed = made.indices._seed
        let buckets = made.indices.capacity
        let capacity = made.capacity
        while made.count < capacity {
            made.insert(Key(id: Int(bitPattern: made.count), group: 0), at: .zero)
        }
        #expect(made.indices._seed == seed)
        #expect(made.indices.capacity == buckets)
        #expect(made.capacity == capacity)
    }

    @Test(arguments: [1, 2, 5, 11, 40])
    func `a move between any two ranks keeps every member findable where the model has it`(size: Int) {
        var made = column(of: 0..<size, collisions: 3)
        var model = (0..<size).map { Key(id: $0, group: $0 / 3) }
        func matches() -> Bool {
            model.indices.allSatisfy { made.position(of: model[$0]) == slot($0) }
                && notes(made) == model.map { [$0.id, $0.note] }
        }
        for first in 0..<size {
            for second in 0..<size {
                let moved = made.move(at: slot(first), to: slot(second))
                #expect(moved)
                model.insert(model.remove(at: first), at: second)
                #expect(matches())
            }
        }
        for id in size..<(size + 40) {
            let key = Key(id: id, group: id / 3)
            made.insert(key, at: slot(0))
            model.insert(key, at: 0)
        }
        #expect(matches())
        while !model.isEmpty {
            #expect(made.remove(at: slot(0)) == model.removeFirst())
            #expect(matches())
        }
        #expect(Hash.Coherence.violations(made).isEmpty)
    }

    @Test
    func `rearranging and removing make no new table`() {
        var made = column(of: 0..<40, collisions: 4)
        let seed = made.indices._seed
        var generator = Generator(random: Model.Random(seed: 7))
        made.shuffle(using: &generator)
        made.sort()
        made.reverse()
        let moved = made.move(at: slot(3), to: slot(30))
        let swapped = made.swap(at: slot(0), with: slot(39))
        _ = made.partition { $0.id < 20 }
        let removed = made.remove(in: slot(5)..<slot(15))
        #expect(moved && swapped && removed)
        made.remove(at: slot(2))
        #expect(made.indices._seed == seed)
        #expect(Hash.Coherence.violations(made).isEmpty)
    }

    @Test
    func `a shared column is copied before it is edited by position`() {
        let original = Buffer<Column<Key>>.Shared(column(of: 0..<9, collisions: 3))
        let edits: [(inout Column<Key>) -> Void] = [
            { $0.insert(Key(id: 99, group: 33), at: slot(4)) },
            { $0.remove(at: slot(4)) },
            { _ = $0.remove(in: slot(2)..<slot(6)) },
            { _ = $0.swap(at: slot(0), with: slot(8)) },
            { _ = $0.move(at: slot(0), to: slot(8)) },
            { $0.sort { $0 > $1 } },
            { $0.reverse() },
            { $0.replace(at: slot(1), with: Key(id: 1, group: 0, note: 5)) },
        ]
        for edit in edits {
            var copy = original
            copy.modify { edit(&$0) }
            let changed = copy.read { notes($0) }
            let kept = original.read { notes($0) }
            let coherent = original.read { Hash.Coherence.violations($0) } + copy.read { Hash.Coherence.violations($0) }
            #expect(changed != kept)
            #expect(kept == (0..<9).map { [$0, 0] })
            #expect(coherent.isEmpty)
        }
    }

    @Test
    func `a swap through the store finds both members at their new positions`() {
        var made = column(of: 0..<5)
        made.swapAt(slot(1), slot(3))
        #expect(notes(made).map(\.[0]) == [0, 3, 2, 1, 4])
        #expect(Hash.Coherence.violations(made).isEmpty)
    }

    @Test
    func `members that cannot be copied are rearranged, and each is destroyed once`() {
        let census = Model.Census()
        do {
            var made = Column<Token>()
            for id in 0..<20 { _ = made.insert(Token(id, census), at: .zero) }
            var generator = Generator(random: Model.Random(seed: 11))
            made.shuffle(using: &generator)
            made.sort { $0.id < $1.id }
            let moved = made.move(at: slot(19), to: .zero)
            let removed = made.remove(in: slot(5)..<slot(10))
            #expect(moved && removed)
            made.removeAll { $0.id % 2 == 0 }
            _ = made.replace(at: .zero, with: Token(19, census))
            var ids: [Int] = []
            made.forEach { ids.append($0.id) }
            #expect(ids == [19, 1, 3, 9, 11, 13, 15, 17])
            let found = made.position(of: Token(11, census))
            #expect(found == slot(4))
        }
        #expect(census.born.sorted() == census.died.sorted())
    }

    @Test
    func `an empty column is rearranged to an empty column`() {
        var made = Column<Key>()
        var generator = Generator(random: Model.Random(seed: 1))
        made.sort()
        made.reverse()
        made.shuffle(using: &generator)
        made.removeAll { _ in true }
        let removed = made.remove(in: .zero..<Index<Key>.zero)
        #expect(removed)
        #expect(made.partition { _ in true } == .zero)
        let isEmpty = made.isEmpty
        #expect(isEmpty)
    }

    @Test
    func `a replacement that is not equal, or for a position past the last member, is refused`() {
        var made = column(of: 0..<3)
        let unequal = made.replace(at: slot(1), with: Key(id: 2, group: 2, note: 5))
        let past = made.replace(at: slot(3), with: Key(id: 3, group: 3))
        #expect(unequal == nil)
        #expect(past == nil)
        #expect(notes(made) == [[0, 0], [1, 0], [2, 0]])
        #expect(Hash.Coherence.violations(made).isEmpty)
    }

    @Test(arguments: [0, 1, 3])
    func `an edit at a position past the last member is refused and changes nothing`(count: Int) {
        var made = column(of: 0..<count)
        for past in [count, count + 1, 100, Int.max] {
            let removed = made.remove(at: slot(past))
            #expect(removed == nil)
            for held in [0, past] {
                let swapped = made.swap(at: slot(held), with: slot(past)) || made.swap(at: slot(past), with: slot(held))
                let moved = made.move(at: slot(held), to: slot(past)) || made.move(at: slot(past), to: slot(held))
                #expect(!swapped && !moved)
            }
            let cut = made.remove(in: .zero..<slot(max(past, count + 1)))
            #expect(!cut)
            #expect(notes(made) == (0..<count).map { [$0, 0] })
            #expect(Hash.Coherence.violations(made).isEmpty)
        }
        let whole = made.remove(in: .zero..<slot(count))
        let isEmpty = made.isEmpty
        #expect(whole && isEmpty)
    }

    @Test
    func `a member that is written before an error is thrown is found at its new value`() {
        struct Refusal: Swift::Error {}
        func write(_ key: inout Key) throws(Refusal) {
            key = Key(id: 70, group: 70)
            throw Refusal()
        }
        var made = column(of: 0..<5)
        #expect(throws: Refusal.self) { try write(&made[slot(2)]) }
        #expect(made.position(of: Key(id: 70, group: 70)) == slot(2))
        let former = made.contains(Key(id: 2, group: 2))
        #expect(!former)
        #expect(Hash.Coherence.violations(made).isEmpty)
    }

    @Test
    func `the first slot past the last member can be begun, and no slot past it read, moved or swapped`() async {
        var made = Column<Int>(minimumCapacity: .init(clamping: 8))
        made.insert(1)
        made.initialize(at: slot(1), to: 2)
        made.swapAt(slot(0), slot(1))
        #expect(made.position(of: 1) == slot(1))
        let last = made.move(at: slot(1))
        #expect(last == 1)
        await #expect(processExitsWith: .failure) {
            var made = Column<Int>(minimumCapacity: .init(clamping: 8))
            made.insert(1)
            _ = made[slot(1)]
        }
        await #expect(processExitsWith: .failure) {
            var made = Column<Int>(minimumCapacity: .init(clamping: 8))
            made.insert(1)
            made[slot(1)] = 2
        }
        await #expect(processExitsWith: .failure) {
            var made = Column<Int>(minimumCapacity: .init(clamping: 8))
            made.insert(1)
            made.swapAt(slot(0), slot(1))
        }
        await #expect(processExitsWith: .failure) {
            var made = Column<Int>(minimumCapacity: .init(clamping: 8))
            made.insert(1)
            made.initialize(at: slot(2), to: 2)
        }
        await #expect(processExitsWith: .failure) {
            var made = Column<Int>(minimumCapacity: .init(clamping: 8))
            made.insert(1)
            made.insert(2)
            _ = made.move(at: slot(0))
        }
        await #expect(processExitsWith: .failure) {
            var made = Column<Int>(minimumCapacity: .init(clamping: 8))
            _ = made.move(at: slot(0))
        }
    }

    @Test
    func `An inserted member lives until the column ends`() {
        let closed = UnsafeMutablePointer<Int>.allocate(capacity: 1)
        unsafe closed.initialize(to: 0)
        defer { unsafe closed.deallocate() }
        var column = Column<Handle>()
        for id in 0..<40 {
            if let rejected = unsafe column.insert(Handle(id: id, closed: closed)) {
                Issue.record("the new member \(rejected.id) was taken for a duplicate")
            }
            #expect(unsafe closed.pointee == 0, "closed at insert \(id)")
        }
        column.removeAll()
        #expect(unsafe closed.pointee == 40)
    }
}
