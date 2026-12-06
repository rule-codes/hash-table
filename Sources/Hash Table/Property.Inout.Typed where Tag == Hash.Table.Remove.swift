import Affine
public import Buffer
public import Buffer_Slots
public import Cardinal
import Cyclic
import Index
public import Memory
public import Memory_Small
import Ordinal
public import Ownership
public import Property
public import Storage
public import Store
public import Tagged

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
}
