import Affine
public import Buffer
public import Buffer_Linear
public import Cardinal
public import Cyclic
public import Index
public import Memory
public import Memory_Small
public import Ordinal
import Ownership
public import Property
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
        public init(minimumCapacity: Tagged<Element, Cardinal> = .zero) {
            let hashCapacity = Self.capacity(for: minimumCapacity)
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
        let words = Tagged<Int, Cardinal>(UInt(bitPattern: Int(bitPattern: capacity) &* 3))
        var planes = Buffer<Storage<Memory.Allocator<Memory.Small<0>>>.Contiguous<Int>>.Linear(minimumCapacity: words)

        planes.append(addingCapacity: words) {
            (span: inout Span<Int>.Output) in
            span.append(repeating: 0, count: Int(bitPattern: words))
        }
        return planes
    }

    @inlinable
    static func word(_ offset: Int) -> Index<Int> {
        Index<Int>(_unchecked: Ordinal(UInt(bitPattern: offset)))
    }

    @inlinable
    package static func capacity(
        for minimumCapacity: Tagged<Element, Cardinal>
    ) -> Tagged<Bucket, Cardinal> {
        let minCap = Int(bitPattern: minimumCapacity)
        guard minCap > 0 else {
            return .zero
        }

        let needed = max(8, (minCap * 10) / 7)

        let powerOfTwo = 1 << (Int.bitWidth - (needed - 1).leadingZeroBitCount)
        return Tagged<Bucket, Cardinal>(UInt(powerOfTwo))
    }

    @inlinable
    static func modulus(of capacity: Tagged<Bucket, Cardinal>) -> Bucket.Position.Modulus {
        do throws(Cyclic.Group.Modulus.Error) {
            return try capacity.map(Cyclic.Group.Modulus.init)
        } catch {
            preconditionFailure("hash table: a table without buckets has no next bucket")
        }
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

// SAFETY: a table is noncopyable and the only owner of its planes, which hold hashes and positions as `Int` and no
// element, so whoever holds it has them alone; nothing outside it points into them.
extension Hash.Table: @unchecked Sendable where Element: Sendable {}

extension Hash.Table where Element: ~Copyable {

    @inlinable
    package subscript(hash bucket: Bucket.Position) -> Int {
        get { _planes[Self.word(Int(bitPattern: bucket))] }
        set { _planes[Self.word(Int(bitPattern: bucket))] = newValue }
    }

    @inlinable
    package subscript(position bucket: Bucket.Position) -> Index<Element> {
        get {
            let raw = _planes[Self.word(Int(bitPattern: capacity) &+ Int(bitPattern: bucket))]
            return Index<Element>(_unchecked: Ordinal(UInt(bitPattern: raw &- _bias)))
        }
        set {
            _planes[Self.word(Int(bitPattern: capacity) &+ Int(bitPattern: bucket))] =
                Int(bitPattern: newValue) &+ _bias
        }
    }

    @inlinable
    package subscript(bucketOfRank rank: Index<Element>) -> Bucket.Position {
        get {
            precondition(Int(bitPattern: rank) < Int(bitPattern: capacity), "hash table: rank out of range")
            let raw = _planes[_slot(ofRank: Int(bitPattern: rank))]
            return Bucket.Position(_unchecked: Ordinal(UInt(bitPattern: raw)))
        }
        set {
            guard Int(bitPattern: rank) < Int(bitPattern: capacity) else { return }
            _planes[_slot(ofRank: Int(bitPattern: rank))] = Int(bitPattern: newValue)
        }
    }

    @inlinable
    package func _slot(ofRank rank: Int) -> Index<Int> {
        let buckets = Int(bitPattern: capacity)
        return Self.word(buckets &* 2 &+ ((rank &+ _bias) & (buckets &- 1)))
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
        if shouldGrow {
            grow()
        }

        let hash = Self.normalize(hashValue)
        var currentBucket = bucket.for(hash: hash)
        var probes = 0
        let cap = Int(bitPattern: capacity)

        while probes < cap {
            let storedHash = self[hash: currentBucket]

            if storedHash == Self.empty {
                self[hash: currentBucket] = hash
                self[position: currentBucket] = position
                self[bucketOfRank: position] = currentBucket
                _count = _count.add.saturating(.one)
                return true
            }

            if storedHash == hash {
                let existingPosition = self[position: currentBucket]
                if equals(existingPosition) {
                    return false
                }
            }

            currentBucket = bucket.next(currentBucket)
            probes &+= 1
        }

        return false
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
        var currentBucket = bucket.for(hash: hash)
        var probes = 0
        let cap = Int(bitPattern: capacity)

        while probes < cap {
            let storedHash = self[hash: currentBucket]

            if storedHash == Self.empty {
                self[hash: currentBucket] = hash
                self[position: currentBucket] = position
                self[bucketOfRank: position] = currentBucket
                _count = _count.add.saturating(.one)
                return true
            }

            if storedHash == hash {
                let existingPosition = self[position: currentBucket]
                if equals(existingPosition, context) {
                    return false
                }
            }

            currentBucket = bucket.next(currentBucket)
            probes &+= 1
        }

        return false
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

        let hash = Self.normalize(hashValue)
        var currentBucket = bucket.for(hash: hash)
        var probes = 0
        let cap = Int(bitPattern: capacity)

        while probes < cap {
            let storedHash = self[hash: currentBucket]

            if storedHash == Self.empty {
                self[hash: currentBucket] = hash
                self[position: currentBucket] = position
                self[bucketOfRank: position] = currentBucket
                _count = _count.add.saturating(.one)
                return
            }

            currentBucket = bucket.next(currentBucket)
            probes &+= 1
        }
    }

    @inlinable
    package mutating func grow() {
        let oldCapacity = capacity
        let newSeed = Self.seed()
        let newCapacity = Tagged<Bucket, Cardinal>(
            UInt(bitPattern: Swift::max(8, Int(bitPattern: oldCapacity) &* 2))
        )
        let newModulus = Self.modulus(of: newCapacity)
        var newPlanes = Self.makePlanes(capacity: newCapacity)

        let oldCapacityRaw = Int(bitPattern: oldCapacity)
        let newCapacityRaw = Int(bitPattern: newCapacity)
        var bucketRaw = 0
        var remaining = Int(bitPattern: _count)
        while bucketRaw < oldCapacityRaw, remaining != 0 {
            let bucket = Bucket.Position(_unchecked: Ordinal(UInt(bitPattern: bucketRaw)))
            let hash = self[hash: bucket]
            if hash != Self.empty {
                let position = self[position: bucket]
                var targetBucket = Self.bucket(for: hash, seed: newSeed, capacity: newCapacity)

                var probes = 0
                while newPlanes[Self.word(Int(bitPattern: targetBucket))] != Self.empty
                    && probes < newCapacityRaw
                {
                    targetBucket = Cyclic.Group.successor(
                        of: targetBucket,
                        modulus: newModulus
                    )
                    probes &+= 1
                }

                newPlanes[Self.word(Int(bitPattern: targetBucket))] = hash
                let rankRaw = Int(bitPattern: position)
                newPlanes[Self.word(newCapacityRaw &+ Int(bitPattern: targetBucket))] = rankRaw

                if rankRaw < newCapacityRaw {
                    newPlanes[Self.word(newCapacityRaw &* 2 &+ rankRaw)] = Int(bitPattern: targetBucket)
                }
                remaining &-= 1
            }
            bucketRaw &+= 1
        }

        _seed = newSeed
        _capacity = newCapacity
        _planes = newPlanes
        _bias = 0
    }
}

extension Hash.Table where Element: ~Copyable {

    @inlinable
    public borrowing func position(
        forHash hashValue: Hash.Value,
        equals: (Index<Element>) -> Bool
    ) -> Index<Element>? {
        guard !isEmpty else { return nil }
        let hash = Self.normalize(hashValue)
        let capacityCount = capacity

        let capacity = Int(bitPattern: capacityCount)
        let mask = capacity &- 1
        var bucket = Int(bitPattern: Self.bucket(for: hash, seed: _seed, capacity: capacityCount))
        var probes = 0

        let hashes = _planes.span
        while probes < capacity {

            let storedHash = unsafe hashes[unchecked: bucket]

            if storedHash == Self.empty {
                return nil
            }

            if storedHash == hash {
                let position = self[
                    position: Bucket.Position(_unchecked: Ordinal(UInt(bitPattern: bucket)))
                ]
                if equals(position) {
                    return position
                }
            }

            bucket = (bucket &+ 1) & mask
            probes &+= 1
        }

        return nil
    }

    @inlinable
    public borrowing func position<Context: ~Copyable>(
        forHash hashValue: Hash.Value,
        context: borrowing Context,
        equals: (Index<Element>, borrowing Context) -> Bool
    ) -> Index<Element>? {
        guard !isEmpty else { return nil }
        let hash = Self.normalize(hashValue)
        let capacityCount = capacity

        let capacity = Int(bitPattern: capacityCount)
        let mask = capacity &- 1
        var bucket = Int(bitPattern: Self.bucket(for: hash, seed: _seed, capacity: capacityCount))
        var probes = 0
        let hashes = _planes.span
        while probes < capacity {

            let storedHash = unsafe hashes[unchecked: bucket]

            if storedHash == Self.empty {
                return nil
            }

            if storedHash == hash {
                let position = self[
                    position: Bucket.Position(_unchecked: Ordinal(UInt(bitPattern: bucket)))
                ]
                if equals(position, context) {
                    return position
                }
            }

            bucket = (bucket &+ 1) & mask
            probes &+= 1
        }

        return nil
    }

    @inlinable
    public borrowing func index(
        forHash hashValue: Hash.Value,
        equals: (Index<Element>) -> Bool
    ) -> Bucket.Position? {
        guard !isEmpty else { return nil }
        let hash = Self.normalize(hashValue)
        let capacityCount = capacity

        let capacity = Int(bitPattern: capacityCount)
        let mask = capacity &- 1
        var bucket = Int(bitPattern: Self.bucket(for: hash, seed: _seed, capacity: capacityCount))
        var probes = 0
        let hashes = _planes.span
        while probes < capacity {

            let storedHash = unsafe hashes[unchecked: bucket]

            if storedHash == Self.empty {
                return nil
            }

            if storedHash == hash {
                let found = Bucket.Position(_unchecked: Ordinal(UInt(bitPattern: bucket)))
                let position = self[position: found]
                if equals(position) {
                    return found
                }
            }

            bucket = (bucket &+ 1) & mask
            probes &+= 1
        }

        return nil
    }

    @inlinable
    public borrowing func contains(
        hashValue: Hash.Value,
        equals: (Index<Element>) -> Bool
    ) -> Bool {
        if case .some = position(forHash: hashValue, equals: equals) {
            return true
        }
        return false
    }

    @inlinable
    public borrowing func contains<Context: ~Copyable>(
        forHash hashValue: Hash.Value,
        context: borrowing Context,
        equals: (Index<Element>, borrowing Context) -> Bool
    ) -> Bool {
        if case .some = position(forHash: hashValue, context: context, equals: equals) {
            return true
        }
        return false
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
    package static func bucket(
        for hash: Int,
        seed: Int,
        capacity: Tagged<Bucket, Cardinal>
    ) -> Bucket.Position {
        let count = UInt(bitPattern: Int(bitPattern: capacity))
        return Bucket.Position(_unchecked: Ordinal(UInt(bitPattern: hash ^ seed) % count))
    }

    @inlinable
    public var bucket: Bucket.Ops.View {
        mutating _read {
            yield.init(&self)
        }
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
    package mutating func _shiftChain(into emptied: Bucket.Position) {
        var hole = emptied
        let modulus = Self.modulus(of: capacity)
        var current = Cyclic.Group.successor(of: hole, modulus: modulus)
        while self[hash: current] != Self.empty {
            let ideal = Self.bucket(for: self[hash: current], seed: _seed, capacity: capacity)

            if _distance(from: ideal, to: hole) < _distance(from: ideal, to: current) {
                self[hash: hole] = self[hash: current]
                self[position: hole] = self[position: current]
                self[bucketOfRank: self[position: hole]] = hole
                self[hash: current] = Self.empty
                hole = current
            }
            current = Cyclic.Group.successor(of: current, modulus: modulus)
        }
    }

    @inlinable
    @discardableResult
    public mutating func remove(
        hashValue: Hash.Value,
        equals: (Index<Element>) -> Bool
    ) -> Index<Element>? {
        guard let index = index(forHash: hashValue, equals: equals) else {
            return nil
        }

        let position = self[position: index]
        self[hash: index] = Self.empty
        _count = _count.subtract.saturating(.one)
        _shiftChain(into: index)
        return position
    }

    @inlinable
    @discardableResult
    public mutating func remove<Context: ~Copyable>(
        hashValue: Hash.Value,
        context: borrowing Context,
        equals: (Index<Element>, borrowing Context) -> Bool
    ) -> Index<Element>? {
        guard !isEmpty else { return nil }
        let hash = Self.normalize(hashValue)
        let capacity = self.capacity
        var currentBucket = Self.bucket(for: hash, seed: _seed, capacity: capacity)
        var probes = 0
        let modulus = Self.modulus(of: capacity)
        let capacityRaw = Int(bitPattern: capacity)

        while probes < capacityRaw {
            let storedHash = self[hash: currentBucket]

            if storedHash == Self.empty {
                return nil
            }

            if storedHash == hash {
                let position = self[position: currentBucket]
                if equals(position, context) {
                    self[hash: currentBucket] = Self.empty
                    _count = _count.subtract.saturating(.one)
                    _shiftChain(into: currentBucket)
                    return position
                }
            }

            currentBucket = Cyclic.Group.successor(of: currentBucket, modulus: modulus)
            probes &+= 1
        }

        return nil
    }

    @inlinable
    public mutating func removeAll(capacity retention: Buffer.Retention = .released) {
        _count = .zero
        guard retention == .released else {
            var planes = _planes.mutableSpan()
            planes.withUnsafeMutableBufferPointer { words in
                unsafe words.update(repeating: Self.empty)
            }
            return
        }
        let capacity = Self.capacity(for: .zero)
        _capacity = capacity
        _planes = Self.makePlanes(capacity: capacity)
        _bias = 0
    }

    @inlinable
    package mutating func remove(rank: Index<Element>) {
        let bucket = self[bucketOfRank: rank]
        self[hash: bucket] = Self.empty
        _count = _count.subtract.saturating(.one)
        _shiftChain(into: bucket)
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
        precondition(from < buckets && to < buckets, "hash table: rank out of range")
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
                    for rank in 0..<to { carry(rank &+ 1, to: rank) }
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
