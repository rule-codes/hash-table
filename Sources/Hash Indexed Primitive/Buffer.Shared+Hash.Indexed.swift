public import Buffer
public import Buffer_Linear
public import Buffer_Shared
import Cardinal
import Carrier
public import Hash_Table_Primitive
import Index
public import Memory
public import Memory_Allocator
public import Memory_Allocator_Protocol
import Memory_Small
import Ordinal
public import Ownership
import Property
public import Storage
import Store
import Tagged

extension __BufferShared where Element: ~Copyable, B: ~Copyable {

    /// Shares a hash indexed column.
    ///
    /// The box drains nothing before it destroys the column: the dense storage destroys its own members and
    /// both planes of the index are freed with it, so emptying the column first would refill an index that is
    /// about to be freed.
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

    /// Shares a hash indexed column whose copies detach on write.
    ///
    /// The box drains nothing before it destroys the column, for the reason given on the initializer above.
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
