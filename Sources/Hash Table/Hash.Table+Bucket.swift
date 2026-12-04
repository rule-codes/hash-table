public import Cardinal
public import Cyclic
import Index
public import Ordinal
public import Ownership
public import Property
import Store
public import Tagged

extension Hash.Table.Probe where Element: ~Copyable {

    public typealias View = Property<Hash.Table<Element>.Probe, Hash.Table<Element>>.Inout
        .Typed<Element>
}

extension Hash.Table where Element: ~Copyable {

    @inlinable
    package static func bucket(
        for hash: Int,
        seed: Int,
        capacity: Tagged<Bucket, Cardinal>
    ) -> Bucket.Position {
        Bucket.Position(
            _unchecked: Ordinal(
                UInt(bitPattern: hash ^ seed) % capacity.underlying.rawValue
            )
        )
    }

    @inlinable
    public var bucket: Probe.View {
        mutating _read {
            yield.init(&self)
        }
    }
}

extension Property.Inout.Typed
where Tag == Hash.Table<Element>.Probe, Base == Hash.Table<Element>, Element: ~Copyable {

    @inlinable
    package func `for`(hash: Int) -> Hash.Table<Element>.Bucket.Position {
        let capacity = base.value.capacity
        return Hash.Table<Element>.bucket(for: hash, seed: base.value._seed, capacity: capacity)
    }

    @inlinable
    public func next(_ bucket: Hash.Table<Element>.Bucket.Position) -> Hash.Table<Element>.Bucket.Position {
        let capacity = base.value.capacity
        return Hash.Table<Element>.Bucket.Position.Modular.successor(of: bucket, capacity: capacity)
    }
}
