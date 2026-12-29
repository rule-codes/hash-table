import Affine
public import Buffer
public import Buffer_Linear
public import Cardinal
public import Index
public import Memory
public import Memory_Small
public import Ordinal
import Ownership
public import Standard_Library_Extensions_Span
public import Storage
import Store
public import Tagged

extension Hash {

    // UNFROZEN: its storage planes are still being designed.
    @safe
    public struct Table<Element: ~Copyable>: ~Copyable {

        @usableFromInline
        package var _count: Tagged<Element, Cardinal>

        @usableFromInline
        package var _seed: Int

        @usableFromInline
        package var _capacity: Tagged<Bucket, Cardinal>

        @usableFromInline
        package var _planes: Buffer<Storage<Memory.Allocator<Memory.Small<0>>>.Contiguous<Int>>.Linear

        @usableFromInline
        package var _bias: Int

        @inlinable
        public init(minimumCapacity: __HashTableCapacity<Element> = .init(clamping: .zero)) {
            let hashCapacity = Self.capacity(for: minimumCapacity.count)
            _count = .zero
            _seed = Self.seed()
            _capacity = hashCapacity
            _planes = Self.makePlanes(capacity: hashCapacity)
            _bias = 0
        }

        @inlinable
        package init(
            count: Tagged<Element, Cardinal>,
            seed: Int,
            capacity: Tagged<Bucket, Cardinal>,
            planes: consuming Buffer<Storage<Memory.Allocator<Memory.Small<0>>>.Contiguous<Int>>.Linear,
            bias: Int
        ) {
            _count = count
            _seed = seed
            _capacity = capacity
            _planes = planes
            _bias = bias
        }
    }
}

extension Hash.Table where Element: ~Copyable {

    @inlinable
    static func makePlanes(
        capacity: Tagged<Bucket, Cardinal>
    ) -> Buffer<Storage<Memory.Allocator<Memory.Small<0>>>.Contiguous<Int>>.Linear {
        let words = Storage<Memory.Allocator<Memory.Small<0>>>.Contiguous<Int>.Capacity(
            clamping: Tagged<Int, Cardinal>(UInt(bitPattern: Int(bitPattern: capacity) &* 3))
        )
        var planes = Buffer<Storage<Memory.Allocator<Memory.Small<0>>>.Contiguous<Int>>.Linear(minimumCapacity: words)

        planes.append(addingCapacity: words) {
            (span: inout Span<Int>.Output) in
            span.append(repeating: 0, count: span.freeCapacity)
        }
        return planes
    }

    @inlinable
    package static func capacity(
        for minimumCapacity: Tagged<Element, Cardinal>
    ) -> Tagged<Bucket, Cardinal> {
        let members = UInt(bitPattern: Int(bitPattern: minimumCapacity))
        guard members > 0 else {
            return .zero
        }

        let (tenfold, overflows) = members.multipliedReportingOverflow(by: 10)
        guard !overflows else {
            return Tagged<Bucket, Cardinal>(UInt(1) << 62)
        }
        let needed = Swift::max(8, tenfold / 7)
        return Tagged<Bucket, Cardinal>(UInt(1) << (UInt.bitWidth &- (needed &- 1).leadingZeroBitCount))
    }

    @inlinable
    static func seed() -> Int {
        var generator = SystemRandomNumberGenerator()
        return Int(bitPattern: UInt(truncatingIfNeeded: generator.next() as UInt64))
    }
}

extension Hash.Table where Element: ~Copyable {
    @inlinable
    package static var empty: Int { 0 }

    @inlinable
    package static func normalize(_ hashValue: Hash.Value) -> Int {
        let raw = hashValue.underlying
        return raw == 0 ? 1 : raw
    }
}

extension Hash.Table: Sendable where Element: Sendable {}

extension Hash.Table where Element: ~Copyable {

    @inlinable
    package subscript(word offset: Int) -> Int {
        get { _planes[Index<Int>(_unchecked: Ordinal(UInt(bitPattern: offset)))] }
        set { _planes[Index<Int>(_unchecked: Ordinal(UInt(bitPattern: offset)))] = newValue }
    }

    @inlinable
    package subscript(hash bucket: Bucket.Position) -> Int {
        get { self[word: Int(bitPattern: bucket)] }
        set { self[word: Int(bitPattern: bucket)] = newValue }
    }

    @inlinable
    package subscript(position bucket: Bucket.Position) -> Index<Element> {
        get {
            let raw = self[word: Int(bitPattern: capacity) &+ Int(bitPattern: bucket)]
            return Index<Element>(_unchecked: Ordinal(UInt(bitPattern: raw &- _bias)))
        }
        set {
            self[word: Int(bitPattern: capacity) &+ Int(bitPattern: bucket)] = Int(bitPattern: newValue) &+ _bias
        }
    }

    @inlinable
    package subscript(bucketOfRank rank: Index<Element>) -> Bucket.Position {
        get { Self.bucket(self[word: _slot(ofRank: Int(bitPattern: rank))]) }
        set {
            guard Int(bitPattern: rank) < Int(bitPattern: capacity) else { return }
            self[word: _slot(ofRank: Int(bitPattern: rank))] = Int(bitPattern: newValue)
        }
    }

    @inlinable
    package func _slot(ofRank rank: Int) -> Int {
        let buckets = Int(bitPattern: capacity)
        return buckets &* 2 &+ ((rank &+ _bias) & (buckets &- 1))
    }
}

extension Hash.Table where Element: ~Copyable {

    @inlinable
    @discardableResult
    public mutating func insert(
        position: Index<Element>,
        hashValue: Hash.Value,
        equals: (Index<Element>) -> Bool
    ) -> Bool {
        insert(position: position, hashValue: hashValue, context: ()) { held, _ in equals(held) }
    }

    @inlinable
    @discardableResult
    public mutating func insert<Context: ~Copyable>(
        position: Index<Element>,
        hashValue: Hash.Value,
        context: borrowing Context,
        equals: (Index<Element>, borrowing Context) -> Bool
    ) -> Bool {
        if shouldGrow {
            grow()
        }

        let hash = Self.normalize(hashValue)
        var bucket = ideal(for: hash)
        var stored = self[hash: bucket]
        while stored != Self.empty {
            if stored == hash, equals(self[position: bucket], context) {
                return false
            }
            bucket = next(bucket)
            stored = self[hash: bucket]
        }
        fill(bucket, hash: hash, position: position)
        return true
    }

    @inlinable
    public mutating func insert(
        _unchecked: Void,
        position: Index<Element>,
        hashValue: Hash.Value
    ) {
        if shouldGrow {
            grow()
        }
        add(hash: Self.normalize(hashValue), position: position)
    }

    @inlinable
    package mutating func add(hash: Int, position: Index<Element>) {
        var bucket = ideal(for: hash)
        while self[hash: bucket] != Self.empty {
            bucket = next(bucket)
        }
        fill(bucket, hash: hash, position: position)
    }

    @inlinable
    package mutating func fill(_ bucket: Bucket.Position, hash: Int, position: Index<Element>) {
        self[hash: bucket] = hash
        place(position, in: bucket)
        _count = _count.add.saturating(.one)
    }

    @inlinable
    package mutating func grow() {
        let doubled = Tagged<Bucket, Cardinal>(UInt(bitPattern: Swift::max(8, Int(bitPattern: capacity) &* 2)))
        var grown = Self(
            count: .zero,
            seed: Self.seed(),
            capacity: doubled,
            planes: Self.makePlanes(capacity: doubled),
            bias: 0
        )
        var raw = 0
        while grown._count != _count {
            let bucket = Self.bucket(raw)
            if self[hash: bucket] != Self.empty {
                grown.add(hash: self[hash: bucket], position: self[position: bucket])
            }
            raw &+= 1
        }
        self = grown
    }
}

extension Hash.Table where Element: ~Copyable {

    @inlinable
    package borrowing func find<Context: ~Copyable>(
        _ hashValue: Hash.Value,
        context: borrowing Context,
        equals: (Index<Element>, borrowing Context) -> Bool
    ) -> (bucket: Bucket.Position, position: Index<Element>)? {
        guard !isEmpty else { return nil }
        let hash = Self.normalize(hashValue)
        let mask = Int(bitPattern: capacity) &- 1
        var raw = Int(bitPattern: ideal(for: hash))
        let hashes = _planes.span
        while true {
            let stored = unsafe hashes[unchecked: raw]
            if stored == Self.empty {
                return nil
            }
            if stored == hash {
                let bucket = Self.bucket(raw)
                let position = self[position: bucket]
                if equals(position, context) {
                    return (bucket, position)
                }
            }
            raw = (raw &+ 1) & mask
        }
    }

    @inlinable
    public borrowing func position(
        forHash hashValue: Hash.Value,
        equals: (Index<Element>) -> Bool
    ) -> Index<Element>? {
        find(hashValue, context: ()) { position, _ in equals(position) }?.position
    }

    @inlinable
    public borrowing func position<Context: ~Copyable>(
        forHash hashValue: Hash.Value,
        context: borrowing Context,
        equals: (Index<Element>, borrowing Context) -> Bool
    ) -> Index<Element>? {
        find(hashValue, context: context, equals: equals)?.position
    }

    @inlinable
    public borrowing func index(
        forHash hashValue: Hash.Value,
        equals: (Index<Element>) -> Bool
    ) -> Bucket.Position? {
        find(hashValue, context: ()) { position, _ in equals(position) }?.bucket
    }

    @inlinable
    public borrowing func contains(
        hashValue: Hash.Value,
        equals: (Index<Element>) -> Bool
    ) -> Bool {
        position(forHash: hashValue, equals: equals) != nil
    }

    @inlinable
    public borrowing func contains<Context: ~Copyable>(
        forHash hashValue: Hash.Value,
        context: borrowing Context,
        equals: (Index<Element>, borrowing Context) -> Bool
    ) -> Bool {
        position(forHash: hashValue, context: context, equals: equals) != nil
    }
}

extension Hash.Table where Element: ~Copyable {

    @inlinable
    public var count: Tagged<Element, Cardinal> {
        _count
    }

    @inlinable
    public var isEmpty: Bool {
        _count == .zero
    }

    @inlinable
    public var capacity: Tagged<Bucket, Cardinal> {
        _capacity
    }

    @inlinable
    package var shouldGrow: Bool {
        Int(bitPattern: _count) &* 10 >= Int(bitPattern: capacity) &* 7
    }
}

extension Hash.Table where Element: ~Copyable {

    @inlinable
    public borrowing func clone() -> Self {
        Self(
            count: _count,
            seed: _seed,
            capacity: _capacity,
            planes: _planes.clone(),
            bias: _bias
        )
    }
}

extension Hash.Table where Element: ~Copyable {

    @inlinable
    package static func bucket(_ raw: Int) -> Bucket.Position {
        Bucket.Position(_unchecked: Ordinal(UInt(bitPattern: raw)))
    }

    @inlinable
    package func ideal(for hash: Int) -> Bucket.Position {
        Self.bucket((hash ^ _seed) & (Int(bitPattern: capacity) &- 1))
    }

    @inlinable
    package func next(_ bucket: Bucket.Position) -> Bucket.Position {
        Self.bucket((Int(bitPattern: bucket) &+ 1) & (Int(bitPattern: capacity) &- 1))
    }
}

extension Hash.Table where Element: ~Copyable {

    @inlinable
    package func _distance(from: Bucket.Position, to: Bucket.Position) -> UInt {
        let mask = Int(bitPattern: capacity) &- 1
        let rawTo = Int(bitPattern: to)
        let rawFrom = Int(bitPattern: from)
        return UInt(bitPattern: (rawTo &- rawFrom) & mask)
    }

    @inlinable
    package mutating func vacate(_ bucket: Bucket.Position) {
        self[hash: bucket] = Self.empty
        _count = _count.subtract.saturating(.one)
        var hole = bucket
        var current = next(hole)
        while self[hash: current] != Self.empty {
            let ideal = ideal(for: self[hash: current])
            if _distance(from: ideal, to: hole) < _distance(from: ideal, to: current) {
                self[hash: hole] = self[hash: current]
                place(self[position: current], in: hole)
                self[hash: current] = Self.empty
                hole = current
            }
            current = next(current)
        }
    }

    @inlinable
    @discardableResult
    public mutating func remove(
        hashValue: Hash.Value,
        equals: (Index<Element>) -> Bool
    ) -> Index<Element>? {
        remove(hashValue: hashValue, context: ()) { position, _ in equals(position) }
    }

    @inlinable
    @discardableResult
    public mutating func remove<Context: ~Copyable>(
        hashValue: Hash.Value,
        context: borrowing Context,
        equals: (Index<Element>, borrowing Context) -> Bool
    ) -> Index<Element>? {
        guard let found = find(hashValue, context: context, equals: equals) else { return nil }
        vacate(found.bucket)
        return found.position
    }

    @inlinable
    public mutating func removeAll(capacity retention: Buffer.Retention = .released) {
        _count = .zero
        guard retention == .released else {
            var planes = _planes.mutableSpan()
            planes.update(repeating: Self.empty)
            return
        }
        let capacity = Self.capacity(for: .zero)
        _capacity = capacity
        _planes = Self.makePlanes(capacity: capacity)
        _bias = 0
    }

    @inlinable
    package mutating func remove(rank: Index<Element>) {
        vacate(self[bucketOfRank: rank])
    }
}

extension Hash.Table where Element: ~Copyable {

    @inlinable
    package mutating func swap(rank first: Index<Element>, with second: Index<Element>) {
        let firstBucket = self[bucketOfRank: first]
        let secondBucket = self[bucketOfRank: second]
        place(second, in: firstBucket)
        place(first, in: secondBucket)
    }

    @inlinable
    package mutating func rotate(rank source: Index<Element>, to destination: Index<Element>) {
        let from = Int(bitPattern: source)
        let to = Int(bitPattern: destination)
        guard from != to else { return }
        let buckets = Int(bitPattern: capacity)
        let members = Int(bitPattern: _count)
        let lower = Swift::min(from, to)
        let upper = Swift::max(from, to)
        let shiftsOutside = upper < members && upper &- lower > members / 2
        let old = _bias
        let new = shiftsOutside ? old &+ (from < to ? 1 : -1) : old
        var planes = _planes.mutableSpan()
        planes.withUnsafeMutableBufferPointer { words in
            let positions = unsafe words.baseAddress.unsafelyUnwrapped + buckets
            let base = unsafe positions + buckets
            let mask = buckets &- 1
            let moved = unsafe base[(from &+ old) & mask]
            func carry(_ other: Int, to rank: Int) {
                let bucket = unsafe base[(other &+ new) & mask]
                unsafe base[(rank &+ new) & mask] = bucket
                unsafe positions[bucket] = rank &+ new
            }
            if shiftsOutside {
                if from < to {
                    for rank in stride(from: from &- 1, through: 0, by: -1) { carry(rank &- 1, to: rank) }
                    for rank in stride(from: members &- 1, to: to, by: -1) { carry(rank &- 1, to: rank) }
                } else {
                    for rank in stride(from: 0, to: to, by: 1) { carry(rank &+ 1, to: rank) }
                    for rank in stride(from: from &+ 1, to: members, by: 1) { carry(rank &+ 1, to: rank) }
                }
            } else if from < to {
                for rank in from..<to { carry(rank &+ 1, to: rank) }
            } else {
                for rank in stride(from: from, to: to, by: -1) { carry(rank &- 1, to: rank) }
            }
            unsafe base[(to &+ new) & mask] = moved
            unsafe positions[moved] = to &+ new
        }
        _bias = new
    }

    @inlinable
    package mutating func place(_ rank: Index<Element>, in bucket: Bucket.Position) {
        self[position: bucket] = rank
        self[bucketOfRank: rank] = bucket
    }
}
