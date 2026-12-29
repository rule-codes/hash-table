import Affine
public import Buffer
public import Buffer_Linear
public import Cardinal
public import Hash_Table
public import Index
public import Memory
internal import Memory_Small
public import Ordinal
import Ownership
public import Storage
import Store
public import Tagged

extension __HashIndexed where Dense: ~Copyable {

    @inlinable
    public init<E: ~Copyable, Resource: Memory.Growable & ~Copyable>(
        minimumCapacity: Hash.Table<E>.Capacity = .init(clamping: .zero)
    )
    where Dense == Buffer<Storage<Memory.Allocator<Resource>>.Contiguous<E>>.Linear {
        let elements = Dense(
            minimumCapacity: Storage<Memory.Allocator<Resource>>.Contiguous<E>.Capacity(clamping: minimumCapacity.count)
        )
        let indices = Hash.Table<E>(minimumCapacity: .init(clamping: elements.capacity))
        self.init(elements: elements, indices: indices)
    }

    @inlinable
    public init?<E: ~Copyable, Resource: Memory.Growable & ~Copyable>(elements: consuming Dense)
    where Dense == Buffer<Storage<Memory.Allocator<Resource>>.Contiguous<E>>.Linear {
        let count = elements.count
        let indices = Hash.Table<E>(minimumCapacity: .init(clamping: elements.capacity))
        self.init(elements: elements, indices: indices)
        while self.indices.count != count {
            let slot = self.indices.count.map(Ordinal.init)
            let hashValue = Hash.Value(_unchecked: self.elements[slot].hashValue)
            guard !repeats(slot, hashValue: hashValue) else { return nil }
            self.indices.insert(_unchecked: (), position: slot, hashValue: hashValue)
        }
    }

    @inlinable
    @discardableResult
    public mutating func insert<E: ~Copyable, Resource: Memory.Growable & ~Copyable>(_ element: consuming E) -> E?
    where Dense == Buffer<Storage<Memory.Allocator<Resource>>.Contiguous<E>>.Linear {
        let hashValue = Hash.Value(_unchecked: element.hashValue)
        if case .some = position(matching: hashValue, context: element, equals: { $0 == $1 }) {
            return element
        }
        let position = Index<E>(_unchecked: Ordinal(elements.count.underlying))
        elements.append(element)
        indices.insert(_unchecked: (), position: position, hashValue: hashValue)
        return nil
    }

    @inlinable
    @discardableResult
    public mutating func insert<E: ~Copyable, Resource: Memory.Growable & ~Copyable>(
        _ element: consuming E,
        at position: Index<E>
    ) -> E?
    where Dense == Buffer<Storage<Memory.Allocator<Resource>>.Contiguous<E>>.Linear {
        let end = indices.count.map(Ordinal.init)
        let rejected = insert(element)
        if position < end, holds(end) { relocate(end, to: position) }
        return rejected
    }

    @inlinable
    public mutating func move<E: ~Copyable, Resource: Memory.Growable & ~Copyable>(
        at source: Index<E>,
        to destination: Index<E>
    ) -> Bool
    where Dense == Buffer<Storage<Memory.Allocator<Resource>>.Contiguous<E>>.Linear {
        guard holds(source), holds(destination) else { return false }
        relocate(source, to: destination)
        return true
    }

    @inlinable
    package mutating func relocate<E: ~Copyable, Resource: Memory.Growable & ~Copyable>(
        _ source: Index<E>,
        to destination: Index<E>
    )
    where Dense == Buffer<Storage<Memory.Allocator<Resource>>.Contiguous<E>>.Linear {
        guard source != destination else { return }
        indices.rotate(rank: source, to: destination)
        if let element = elements.remove(at: source) {
            _ = elements.insert(element, at: destination)
        }
    }

    @inlinable
    @discardableResult
    public mutating func remove<E: ~Copyable, Resource: Memory.Growable & ~Copyable>(at position: Index<E>) -> E?
    where Dense == Buffer<Storage<Memory.Allocator<Resource>>.Contiguous<E>>.Linear {
        guard holds(position) else { return nil }
        let last = Self.rank(Int(bitPattern: indices.count) &- 1)
        indices.rotate(rank: position, to: last)
        indices.remove(rank: last)
        return elements.remove(at: position)
    }

    @inlinable
    public mutating func remove<E: ~Copyable, Resource: Memory.Growable & ~Copyable>(_ element: borrowing E) -> E?
    where Dense == Buffer<Storage<Memory.Allocator<Resource>>.Contiguous<E>>.Linear {
        guard let position = position(of: element) else { return nil }
        return remove(at: position)
    }

    @inlinable
    public mutating func removeAll<E: ~Copyable, Resource: Memory.Growable & ~Copyable>(
        capacity retention: Buffer.Retention = .kept
    )
    where Dense == Buffer<Storage<Memory.Allocator<Resource>>.Contiguous<E>>.Linear {
        elements.removeAll(capacity: retention)
        indices.removeAll(capacity: retention)
    }

    @inlinable
    public mutating func reserve<E: ~Copyable, Resource: Memory.Growable & ~Copyable>(
        minimum minimumCapacity: Hash.Table<E>.Capacity
    )
    where Dense == Buffer<Storage<Memory.Allocator<Resource>>.Contiguous<E>>.Linear {
        elements.reserve(
            minimum: Storage<Memory.Allocator<Resource>>.Contiguous<E>.Capacity(clamping: minimumCapacity.count)
        )
    }

    @inlinable
    public func withSpan<E: ~Copyable, Resource: Memory.Growable & ~Copyable, R: ~Copyable, Failure: Swift::Error>(
        _ body: (Swift::Span<E>) throws(Failure) -> R
    ) throws(Failure) -> R
    where Dense == Buffer<Storage<Memory.Allocator<Resource>>.Contiguous<E>>.Linear {
        try body(elements.span)
    }
}

extension __HashIndexed where Dense: ~Copyable {

    @inlinable
    public func clone<E, Resource: Memory.Growable & ~Copyable>() -> Self
    where
        Dense == Buffer<Storage<Memory.Allocator<Resource>>.Contiguous<E>>.Linear,
        E: Copyable
    {
        Self(elements: elements.clone(), indices: indices.clone())
    }
}

extension __HashIndexed where Dense: ~Copyable {

    @inlinable
    public mutating func remove<E: ~Copyable, Context: ~Copyable, Resource: Memory.Growable & ~Copyable>(
        matching hashValue: Hash.Value,
        context: borrowing Context,
        equals: (borrowing E, borrowing Context) -> Bool
    ) -> E?
    where Dense == Buffer<Storage<Memory.Allocator<Resource>>.Contiguous<E>>.Linear {
        guard let position = position(matching: hashValue, context: context, equals: equals) else {
            return nil
        }
        return remove(at: position)
    }
}
