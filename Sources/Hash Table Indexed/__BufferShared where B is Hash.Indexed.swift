public import Buffer
public import Buffer_Linear
public import Buffer_Sharing
import Cardinal
import Carrier
public import Hash_Table
import Index
public import Memory
import Memory_Small
import Ordinal
public import Ownership
import Property
public import Storage
import Store
import Tagged

extension __BufferShared where Element: ~Copyable, B: ~Copyable {

    @inlinable
    public init<Resource: Memory.Growable & SendableMetatype & ~Copyable>(
        _ column:
            consuming Hash.Indexed<
                Buffer<Storage<Memory.Allocator<Resource>>.Contiguous<Element>>.Linear
            >
    )
    where
        B == Hash.Indexed<
            Buffer<Storage<Memory.Allocator<Resource>>.Contiguous<Element>>.Linear
        >,
        Element: Swift::Hashable & SendableMetatype
    {
        self.init(box: Ownership.Box(column, drain: { _ in }))
    }
}

extension __BufferShared where Element: Copyable, B: ~Copyable {

    @inlinable
    public init<Resource: Memory.Growable & SendableMetatype & ~Copyable>(
        _ column:
            consuming Hash.Indexed<
                Buffer<Storage<Memory.Allocator<Resource>>.Contiguous<Element>>.Linear
            >
    )
    where
        B == Hash.Indexed<
            Buffer<Storage<Memory.Allocator<Resource>>.Contiguous<Element>>.Linear
        >,
        Element: Swift::Hashable & SendableMetatype
    {
        self.init(
            box: Ownership.Box(
                column,
                drain: { _ in },
                clone: { $0.clone() }
            )
        )
    }
}
