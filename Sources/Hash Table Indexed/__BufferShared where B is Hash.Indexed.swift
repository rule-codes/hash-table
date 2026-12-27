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
        self.init(box: Ownership.Box(unchecked: column, strategy: _SharedIndexed<Resource, Element>.self))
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
        self.init(box: Ownership.Box(column, strategy: _SharedIndexed<Resource, Element>.self))
    }
}

@usableFromInline
internal enum _SharedIndexed<Resource: Memory.Growable & SendableMetatype & ~Copyable, Element: Swift::Hashable & SendableMetatype & ~Copyable> {}

extension _SharedIndexed: Ownership.Drain where Resource: ~Copyable, Element: ~Copyable {

    @usableFromInline
    internal typealias Value = Hash.Indexed<Buffer<Storage<Memory.Allocator<Resource>>.Contiguous<Element>>.Linear>

    @usableFromInline
    internal static func drain(_ value: inout Value) {}
}

extension _SharedIndexed: Ownership.Clone where Resource: ~Copyable {

    @usableFromInline
    internal static func clone(_ value: borrowing Value) -> Value {
        value.clone()
    }
}
