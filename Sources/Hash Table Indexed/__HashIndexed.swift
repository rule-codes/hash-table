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
public import Store
public import Tagged

extension __HashIndexed where Dense: ~Copyable {

    @inlinable
    public init<E: ~Copyable, Resource: Memory.Growable & ~Copyable>(minimumCapacity: Tagged<E, Cardinal> = .zero)
    where Dense == Buffer<Storage<Memory.Allocator<Resource>>.Contiguous<E>>.Linear {
        self.init(
            elements: Dense(minimumCapacity: minimumCapacity),
            count: .zero
        )
    }

    @inlinable
    @discardableResult
    public mutating func insert<E: ~Copyable, Resource: Memory.Growable & ~Copyable>(_ element: consuming E) -> E?
    where Dense == Buffer<Storage<Memory.Allocator<Resource>>.Contiguous<E>>.Linear {
        let hashValue = Hash.Value(_unchecked: element.hashValue)
        let duplicate = indices.position(forHash: hashValue, context: element) {
            position,
            candidate in
            elements[position] == candidate
        }
        if case .some = duplicate {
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
        if position < end, holds(end) { move(at: end, to: position) }
        return rejected
    }

    @inlinable
    public mutating func move<E: ~Copyable, Resource: Memory.Growable & ~Copyable>(
        at source: Index<E>,
        to destination: Index<E>
    )
    where Dense == Buffer<Storage<Memory.Allocator<Resource>>.Contiguous<E>>.Linear {
        precondition(holds(source) && holds(destination))
        guard source != destination else { return }
        indices.rotate(rank: source, to: destination)
        if let element = elements.remove(at: source) {
            _ = elements.insert(element, at: destination)
        }
    }

    @inlinable
    @discardableResult
    public mutating func remove<E: ~Copyable, Resource: Memory.Growable & ~Copyable>(at position: Index<E>) -> E
    where Dense == Buffer<Storage<Memory.Allocator<Resource>>.Contiguous<E>>.Linear {
        let last = Self.rank(Int(bitPattern: indices.count) &- 1)
        move(at: position, to: last)
        return move(at: last)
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
        minimum minimumCapacity: Tagged<E, Cardinal>
    )
    where Dense == Buffer<Storage<Memory.Allocator<Resource>>.Contiguous<E>>.Linear {
        elements.reserve(minimum: minimumCapacity)
    }

    @inlinable
    public func withSpan<E: ~Copyable, Resource: Memory.Growable & ~Copyable, R: ~Copyable, Failure: Swift::Error>(
        _ body: (Swift::Span<E>) throws(Failure) -> R
    ) throws(Failure) -> R
    where Dense == Buffer<Storage<Memory.Allocator<Resource>>.Contiguous<E>>.Linear {
        try body(elements.span)
    }

    @inlinable
    public func forEach(_ body: (borrowing Dense.Element) -> Void) {
        var raw = 0
        let end = Int(bitPattern: indices.count)
        while raw < end {
            let slot = Index<Dense.Element>(_unchecked: Ordinal(UInt(bitPattern: raw)))
            body(elements[slot])
            raw &+= 1
        }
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
    public func position<E: ~Copyable, Context: ~Copyable, Resource: Memory.Growable & ~Copyable>(
        matching hashValue: Hash.Value,
        context: borrowing Context,
        equals: (borrowing E, borrowing Context) -> Bool
    ) -> Index<E>?
    where Dense == Buffer<Storage<Memory.Allocator<Resource>>.Contiguous<E>>.Linear {
        indices.position(forHash: hashValue, context: context) { position, context in
            equals(elements[position], context)
        }
    }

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
