import Affine
public import Buffer
public import Buffer_Linear
public import Cardinal
public import Hash_Table
public import Index
public import Memory
public import Memory_Allocator
public import Memory_Allocator_Protocol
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
        let position = Index<E>(_unchecked: Ordinal(elements.count.underlying.rawValue))
        elements.append(element)
        indices.insert(_unchecked: (), position: position, hashValue: hashValue)
        return nil
    }

    @inlinable
    public mutating func remove<E: ~Copyable, Resource: Memory.Growable & ~Copyable>(_ element: borrowing E) -> E?
    where Dense == Buffer<Storage<Memory.Allocator<Resource>>.Contiguous<E>>.Linear {
        guard let position = position(of: element) else { return nil }

        let storedHash = Hash.Value(_unchecked: elements[position].hashValue)
        let erased = indices.remove(hashValue: storedHash, context: position) { candidate, removed in
            candidate.underlying.rawValue == removed.underlying.rawValue
        }
        precondition(erased?.underlying.rawValue == position.underlying.rawValue)

        let removed = _removeShiftingDown(at: position)

        indices.positions.decrement(after: position)
        return removed
    }

    @inlinable
    public mutating func removeAll<E: ~Copyable, Resource: Memory.Growable & ~Copyable>(
        capacity retention: Buffer.Retention = .kept
    )
    where Dense == Buffer<Storage<Memory.Allocator<Resource>>.Contiguous<E>>.Linear {
        elements.removeAll(capacity: retention)
        indices.remove.all(capacity: retention)
    }

    @available(*, deprecated, message: "rewrite: removeAll(capacity: $0 ? .kept : .released)")
    @inlinable
    public mutating func removeAll<E: ~Copyable, Resource: Memory.Growable & ~Copyable>(
        // swift-linter:disable:next bool public parameter
        // REASON: the deprecated forwarder keeps the old signature for one landing; `removeAll(capacity:)` replaces it.
        keepingCapacity: Bool
    )
    where Dense == Buffer<Storage<Memory.Allocator<Resource>>.Contiguous<E>>.Linear {
        removeAll(capacity: keepingCapacity ? .kept : .released)
    }

    @inlinable
    public func forEach(_ body: (borrowing Dense.Element) -> Void) {
        var raw: UInt = 0
        let end = indices.count.underlying.rawValue
        while raw < end {
            let slot = Index<Dense.Element>(_unchecked: Ordinal(raw))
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

        let storedHash = Hash.Value(_unchecked: elements[position].hashValue)
        let erased = indices.remove(hashValue: storedHash, context: position) { candidate, removed in
            candidate.underlying.rawValue == removed.underlying.rawValue
        }
        precondition(erased?.underlying.rawValue == position.underlying.rawValue)

        let removed = _removeShiftingDown(at: position)

        indices.positions.decrement(after: position)
        return removed
    }
}

extension __HashIndexed where Dense: ~Copyable {

    @inlinable
    package mutating func _removeShiftingDown<E: ~Copyable, Resource: Memory.Growable & ~Copyable>(at position: Index<E>) -> E
    where Dense == Buffer<Storage<Memory.Allocator<Resource>>.Contiguous<E>>.Linear {

        var frontier = elements.count.underlying.rawValue &- 1
        var carry = elements.move(at: Index<E>(_unchecked: Ordinal(frontier)))
        while position.underlying.rawValue < frontier {
            frontier &-= 1
            let slot = Index<E>(_unchecked: Ordinal(frontier))
            swap(&carry, &elements[slot])
        }
        return carry
    }
}
