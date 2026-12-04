import Affine
public import Buffer
public import Buffer_Slots
public import Cardinal
public import Cyclic
public import Index
public import Memory
public import Memory_Allocator
public import Memory_Small
public import Ordinal
public import Ownership
public import Property
public import Storage
public import Store
public import Tagged

extension Hash.Table.Remove where Element: ~Copyable {

    public typealias View = Property<Hash.Table<Element>.Remove, Hash.Table<Element>>.Inout.Typed<
        Element
    >
}

extension Hash.Table where Element: ~Copyable {

    @inlinable
    package func _distance(from: Bucket.Position, to: Bucket.Position) -> UInt {
        let mask = capacity.underlying.rawValue &- 1
        let rawTo = to.underlying.rawValue
        let rawFrom = from.underlying.rawValue
        return (rawTo &- rawFrom) & mask
    }

    @inlinable
    package mutating func _shiftChain(into emptied: Bucket.Position) {
        var hole = emptied
        var current = Bucket.Position.Modular.successor(of: hole, capacity: capacity)
        while self[hash: current] != Self.empty {
            let ideal = Self.bucket(for: self[hash: current], seed: _seed, capacity: capacity)

            if _distance(from: ideal, to: hole) < _distance(from: ideal, to: current) {
                self[hash: hole] = self[hash: current]
                self[position: hole] = self[position: current]
                self[bucketOfRank: self[position: hole]] = hole
                self[hash: current] = Self.empty
                hole = current
            }
            current = Bucket.Position.Modular.successor(of: current, capacity: capacity)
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
        var probes: UInt = 0

        while probes < capacity.underlying.rawValue {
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

            currentBucket = Bucket.Position.Modular.successor(of: currentBucket, capacity: capacity)
            probes &+= 1
        }

        return nil
    }

    @inlinable
    public mutating func remove(at bucketIdx: Bucket.Position) {
        precondition(self[hash: bucketIdx] != Self.empty)
        self[hash: bucketIdx] = Self.empty
        _count = _count.subtract.saturating(.one)
        _shiftChain(into: bucketIdx)
    }

    @inlinable
    public var remove: Remove.View {
        mutating _read {
            yield.init(&self)
        }
        mutating _modify {
            var view: Remove.View = .init(&self)
            yield &view
        }
    }
}

extension Property.Inout.Typed
where Tag == Hash.Table<Element>.Remove, Base == Hash.Table<Element>, Element: ~Copyable {

    @inlinable
    public mutating func all(capacity retention: Buffer.Retention = .released) {
        if retention == .kept {
            base.value._buffer.fill(metadata: Hash.Table<Element>.empty)
            base.value._buffer.fill(payload: 0)
            base.value._count = .zero

        } else {
            let hashCapacity = Hash.Table<Element>.capacity(for: .zero)
            var buffer = Buffer<
                Store.Split<
                    Storage<Memory.Allocator<Memory.Small<0>>>.Contiguous<Int>,
                    Storage<Memory.Allocator<Memory.Small<0>>>.Contiguous<Int>
                >
            >.Slots(
                capacity: hashCapacity.retag(Int.self),
                metadataInitial: Hash.Table<Element>.empty
            )
            buffer.fill(payload: 0)
            base.value._buffer = buffer
            base.value._rankToBucket = Hash.Table<Element>.makeRankPlane(
                capacity: hashCapacity
            )
            base.value._count = .zero
        }
    }

    @available(*, deprecated, message: "rewrite: all(capacity: $0 ? .kept : .released)")
    @inlinable
    public mutating func all(
        // swift-linter:disable:next bool public parameter
        // REASON: the deprecated forwarder keeps the old signature for one landing; `all(capacity:)` replaces it.
        keepingCapacity: Bool
    ) {
        all(capacity: keepingCapacity ? .kept : .released)
    }
}
