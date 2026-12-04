import Affine
public import Buffer
public import Buffer_Linear
public import Buffer_Slots
public import Cardinal
public import Cyclic
import Index
public import Memory
public import Memory_Allocator
public import Memory_Small
import Ordinal
import Ownership
public import Standard_Library_Extensions_Span
public import Storage
public import Store
public import Tagged

extension Hash {

    @safe
    @frozen
    public struct Table<Element: ~Copyable>: ~Copyable {

        @usableFromInline
        package var _count: Tagged<Element, Cardinal>

        @usableFromInline
        package var _seed: Int

        @usableFromInline
        package var _buffer:
            Buffer<
                Store.Split<
                    Storage<Memory.Allocator<Memory.Small<0>>>.Contiguous<Int>,
                    Storage<Memory.Allocator<Memory.Small<0>>>.Contiguous<Int>
                >
            >.Slots

        @usableFromInline
        package var _rankToBucket: Buffer<Storage<Memory.Allocator<Memory.Small<0>>>.Contiguous<Int>>.Linear

        @inlinable
        public init(minimumCapacity: Tagged<Element, Cardinal> = .zero) {
            let hashCapacity = Self.capacity(for: minimumCapacity)
            _count = .zero
            _seed = Self.seed()
            var buffer = Buffer<
                Store.Split<
                    Storage<Memory.Allocator<Memory.Small<0>>>.Contiguous<Int>,
                    Storage<Memory.Allocator<Memory.Small<0>>>.Contiguous<Int>
                >
            >.Slots(
                capacity: hashCapacity.retag(Int.self),
                metadataInitial: Self.empty
            )
            buffer.fill(payload: 0)
            _buffer = buffer
            _rankToBucket = Self.makeRankPlane(capacity: hashCapacity)
        }

        /// Composes a table from planes that already agree with each other.
        @inlinable
        package init(
            count: Tagged<Element, Cardinal>,
            seed: Int,
            buffer:
                consuming Buffer<
                    Store.Split<
                        Storage<Memory.Allocator<Memory.Small<0>>>.Contiguous<Int>,
                        Storage<Memory.Allocator<Memory.Small<0>>>.Contiguous<Int>
                    >
                >.Slots,
            rankToBucket: consuming Buffer<Storage<Memory.Allocator<Memory.Small<0>>>.Contiguous<Int>>.Linear
        ) {
            _count = count
            _seed = seed
            _buffer = buffer
            _rankToBucket = rankToBucket
        }

        @inlinable
        static func makeRankPlane(
            capacity: Tagged<Bucket, Cardinal>
        ) -> Buffer<Storage<Memory.Allocator<Memory.Small<0>>>.Contiguous<Int>>.Linear {
            var plane = Buffer<Storage<Memory.Allocator<Memory.Small<0>>>.Contiguous<Int>>.Linear(
                minimumCapacity: capacity.retag(Int.self)
            )

            plane.append(addingCapacity: capacity.retag(Int.self)) {
                (span: inout Span<Int>.Output) in
                span.append(repeating: 0, count: span.freeCapacity)
            }
            return plane
        }

        /// The bucket count for a table that should hold `minimumCapacity` members.
        ///
        /// A table asked to hold none has no buckets, so making and dropping it allocates nothing. Its first
        /// insert grows it to eight.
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
        static func seed() -> Int {
            var generator = SystemRandomNumberGenerator()
            return Int(bitPattern: UInt(truncatingIfNeeded: generator.next() as UInt64))
        }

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

// SAFETY: a table is noncopyable and the only owner of its two planes, which hold hashes and positions as `Int` and no
// element, so whoever holds it has them alone; nothing outside it points into them.
extension Hash.Table: @unsafe @unchecked Sendable where Element: Sendable {}

extension Hash.Table where Element: ~Copyable {

    @inlinable
    package subscript(hash bucket: Bucket.Position) -> Int {
        get { _buffer[metadata: bucket.retag(Int.self)] }
        set { _buffer[metadata: bucket.retag(Int.self)] = newValue }
    }

    @inlinable
    package subscript(position bucket: Bucket.Position) -> Index<Element> {
        get {
            let raw = _buffer[payload: bucket.retag(Int.self)]
            return Index<Element>(_unchecked: Ordinal(UInt(bitPattern: raw)))
        }
        set {
            _buffer[payload: bucket.retag(Int.self)] = Int(
                bitPattern: newValue.underlying.rawValue
            )
        }
    }

    @inlinable
    package subscript(bucketOfRank rank: Index<Element>) -> Bucket.Position {
        get {
            let raw = _rankToBucket[
                Index<Int>(_unchecked: Ordinal(rank.underlying.rawValue))
            ]
            return Bucket.Position(_unchecked: Ordinal(UInt(bitPattern: raw)))
        }
        set {
            let raw = Int(bitPattern: rank.underlying.rawValue)
            guard raw < Int(bitPattern: _rankToBucket.count.underlying.rawValue) else { return }
            _rankToBucket[Index<Int>(_unchecked: Ordinal(UInt(bitPattern: raw)))] = Int(
                bitPattern: newValue.underlying.rawValue
            )
        }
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
        var probes: UInt = 0
        let cap = capacity

        while probes < cap.underlying.rawValue {
            let storedHash = self[hash: currentBucket]

            if storedHash == Self.empty {
                self[hash: currentBucket] = hash
                self[position: currentBucket] = position
                self[bucketOfRank: position] = currentBucket
                _count = Tagged(_unchecked: Cardinal(_count.underlying.rawValue &+ 1))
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
        var probes: UInt = 0
        let cap = capacity

        while probes < cap.underlying.rawValue {
            let storedHash = self[hash: currentBucket]

            if storedHash == Self.empty {
                self[hash: currentBucket] = hash
                self[position: currentBucket] = position
                self[bucketOfRank: position] = currentBucket
                _count = Tagged(_unchecked: Cardinal(_count.underlying.rawValue &+ 1))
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
        var probes: UInt = 0
        let cap = capacity

        while probes < cap.underlying.rawValue {
            let storedHash = self[hash: currentBucket]

            if storedHash == Self.empty {
                self[hash: currentBucket] = hash
                self[position: currentBucket] = position
                self[bucketOfRank: position] = currentBucket
                _count = Tagged(_unchecked: Cardinal(_count.underlying.rawValue &+ 1))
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
            Swift::max(8, oldCapacity.underlying.rawValue &* 2)
        )
        var newBuffer = Buffer<
            Store.Split<
                Storage<Memory.Allocator<Memory.Small<0>>>.Contiguous<Int>,
                Storage<Memory.Allocator<Memory.Small<0>>>.Contiguous<Int>
            >
        >.Slots(
            capacity: newCapacity.retag(Int.self),
            metadataInitial: Self.empty
        )
        newBuffer.fill(payload: 0)
        var newPlane = Self.makeRankPlane(capacity: newCapacity)

        var bucketRaw: UInt = 0
        var remaining = _count.underlying.rawValue
        while bucketRaw < oldCapacity.underlying.rawValue, remaining != 0 {
            let bucket = Bucket.Position(_unchecked: Ordinal(bucketRaw))
            let hash = self[hash: bucket]
            if hash != Self.empty {
                let position = self[position: bucket]
                var targetBucket = Self.bucket(for: hash, seed: newSeed, capacity: newCapacity)

                var probes: UInt = 0
                while newBuffer[metadata: targetBucket.retag(Int.self)] != Self.empty
                    && probes < newCapacity.underlying.rawValue
                {
                    targetBucket = Bucket.Position.Modular.successor(
                        of: targetBucket,
                        capacity: newCapacity
                    )
                    probes &+= 1
                }

                newBuffer[metadata: targetBucket.retag(Int.self)] = hash
                let rankRaw = Int(bitPattern: position.underlying.rawValue)
                newBuffer[payload: targetBucket.retag(Int.self)] = rankRaw

                if rankRaw < Int(bitPattern: newPlane.count.underlying.rawValue) {
                    newPlane[Index<Int>(_unchecked: Ordinal(UInt(bitPattern: rankRaw)))] = Int(
                        bitPattern: targetBucket.underlying.rawValue
                    )
                }
                remaining &-= 1
            }
            bucketRaw &+= 1
        }

        _seed = newSeed
        _buffer = newBuffer
        _rankToBucket = newPlane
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

        let capacity = Int(bitPattern: capacityCount.underlying.rawValue)
        let mask = capacity &- 1
        var bucket = Int(
            bitPattern: Self.bucket(for: hash, seed: _seed, capacity: capacityCount).underlying
                .rawValue
        )
        var probes = 0

        return unsafe _buffer.withUnsafePointer {
            (hashes: UnsafePointer<Int>) -> Index<Element>? in
            while probes < capacity {

                let storedHash = unsafe hashes[bucket]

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

        let capacity = Int(bitPattern: capacityCount.underlying.rawValue)
        let mask = capacity &- 1
        var bucket = Int(
            bitPattern: Self.bucket(for: hash, seed: _seed, capacity: capacityCount).underlying
                .rawValue
        )
        var probes = 0
        return unsafe _buffer.withUnsafePointer {
            (hashes: UnsafePointer<Int>) -> Index<Element>? in
            while probes < capacity {

                let storedHash = unsafe hashes[bucket]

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
    }

    @inlinable
    public borrowing func index(
        forHash hashValue: Hash.Value,
        equals: (Index<Element>) -> Bool
    ) -> Bucket.Position? {
        guard !isEmpty else { return nil }
        let hash = Self.normalize(hashValue)
        let capacityCount = capacity

        let capacity = Int(bitPattern: capacityCount.underlying.rawValue)
        let mask = capacity &- 1
        var bucket = Int(
            bitPattern: Self.bucket(for: hash, seed: _seed, capacity: capacityCount).underlying
                .rawValue
        )
        var probes = 0
        return unsafe _buffer.withUnsafePointer { (hashes: UnsafePointer<Int>) -> Bucket.Position? in
            while probes < capacity {

                let storedHash = unsafe hashes[bucket]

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
    }

    @inlinable
    public borrowing func index<Context: ~Copyable>(
        forHash hashValue: Hash.Value,
        context: borrowing Context,
        equals: (Index<Element>, borrowing Context) -> Bool
    ) -> Bucket.Position? {
        guard !isEmpty else { return nil }
        let hash = Self.normalize(hashValue)
        let capacityCount = capacity

        let capacity = Int(bitPattern: capacityCount.underlying.rawValue)
        let mask = capacity &- 1
        var bucket = Int(
            bitPattern: Self.bucket(for: hash, seed: _seed, capacity: capacityCount).underlying
                .rawValue
        )
        var probes = 0
        return unsafe _buffer.withUnsafePointer { (hashes: UnsafePointer<Int>) -> Bucket.Position? in
            while probes < capacity {

                let storedHash = unsafe hashes[bucket]

                if storedHash == Self.empty {
                    return nil
                }

                if storedHash == hash {
                    let found = Bucket.Position(_unchecked: Ordinal(UInt(bitPattern: bucket)))
                    let position = self[position: found]
                    if equals(position, context) {
                        return found
                    }
                }

                bucket = (bucket &+ 1) & mask
                probes &+= 1
            }

            return nil
        }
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
        _count.underlying.rawValue == 0
    }

    @inlinable
    public var capacity: Tagged<Bucket, Cardinal> {
        _buffer.capacity.retag(Bucket.self)
    }

    @inlinable
    package var shouldGrow: Bool {
        _count.underlying.rawValue &* 10 >= capacity.underlying.rawValue &* 7
    }
}

extension Hash.Table where Element: ~Copyable {

    @inlinable
    public borrowing func clone() -> Self {
        Self(
            count: _count,
            seed: _seed,
            buffer: _buffer.clone(),
            rankToBucket: _rankToBucket.clone()
        )
    }
}

extension Hash.Table where Element: ~Copyable {

    /// The fleet's one type for what emptying a container does with its capacity is `Buffer.Retention`.
    @available(*, deprecated, renamed: "Buffer.Retention")
    public typealias Retention = Buffer<Element>.Retention
}
