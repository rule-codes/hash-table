public import Cardinal
public import Cyclic
import Index
import Ordinal
public import Ownership
public import Property
import Store
public import Tagged

extension Property.Inout.Typed
where Tag == Hash.Table<Element>.Bucket.Ops, Base == Hash.Table<Element>, Element: ~Copyable {

    @inlinable
    package func `for`(hash: Int) -> Hash.Table<Element>.Bucket.Position {
        let capacity = base.value.capacity
        return Hash.Table<Element>.bucket(for: hash, seed: base.value._seed, capacity: capacity)
    }

    @inlinable
    public func next(_ bucket: Hash.Table<Element>.Bucket.Position) -> Hash.Table<Element>.Bucket.Position {
        let capacity = base.value.capacity
        return Cyclic.Group.successor(of: bucket, modulus: Hash.Table<Element>.modulus(of: capacity))
    }
}
