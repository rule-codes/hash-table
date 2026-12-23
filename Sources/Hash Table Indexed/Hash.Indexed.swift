public import Buffer
public import Cardinal
public import Hash_Table
public import Index
public import Ordinal
import Ownership
import Storage
public import Store
public import Tagged

extension Hash {

    public typealias Indexed = __HashIndexed
}

@_documentation(visibility: public)
@frozen
public struct __HashIndexed<Dense: Store.`Protocol` & ~Copyable>: ~Copyable
where Dense.Element: Swift::Hashable {

    @usableFromInline
    package var elements: Dense

    @usableFromInline
    package var indices: Hash.Table<Dense.Element>

    @inlinable
    public init(elements: consuming Dense, count: Tagged<Dense.Element, Cardinal>) {
        precondition(count.underlying.rawValue <= elements.capacity.underlying.rawValue)
        var indices = Hash.Table<Dense.Element>(minimumCapacity: elements.capacity)
        var raw: UInt = 0
        while raw < count.underlying.rawValue {
            let slot = Index<Dense.Element>(_unchecked: Ordinal(raw))
            let hashValue = Hash.Value(_unchecked: elements[slot].hashValue)
            let duplicate = indices.position(forHash: hashValue, context: slot) { position, member in
                elements[position] == elements[member]
            }
            precondition(duplicate == nil)
            indices.insert(_unchecked: (), position: slot, hashValue: hashValue)
            raw &+= 1
        }
        self.elements = elements
        self.indices = indices
    }
}

extension __HashIndexed where Dense: ~Copyable {

    @inlinable
    package init(elements: consuming Dense, indices: consuming Hash.Table<Dense.Element>) {
        self.elements = elements
        self.indices = indices
    }
}

extension __HashIndexed: Sendable where Dense: Sendable & ~Copyable, Dense.Element: Sendable {}

extension __HashIndexed: Store.`Protocol` where Dense: ~Copyable {

    public typealias Element = Dense.Element

    @inlinable
    public var capacity: Tagged<Dense.Element, Cardinal> { elements.capacity }

    @inlinable
    public subscript(slot: Index<Dense.Element>) -> Dense.Element {
        _read {
            yield elements[slot]
        }
        _modify {
            let oldHash = Hash.Value(_unchecked: elements[slot].hashValue)
            yield &elements[slot]
            let newHash = Hash.Value(_unchecked: elements[slot].hashValue)
            let duplicate = indices.position(forHash: newHash, context: slot) { position, written in
                position != written
                    && elements[position] == elements[written]
            }
            precondition(duplicate == nil)
            if oldHash != newHash {
                indices.remove(hashValue: oldHash, context: slot) { position, mutated in
                    position == mutated
                }
                indices.insert(_unchecked: (), position: slot, hashValue: newHash)
            }
        }
    }

    @inlinable
    public mutating func initialize(
        at slot: Index<Dense.Element>,
        to element: consuming Dense.Element
    ) {
        precondition(Int(bitPattern: slot) == Int(bitPattern: indices.count))
        let hashValue = Hash.Value(_unchecked: element.hashValue)
        elements.initialize(at: slot, to: element)
        indices.insert(_unchecked: (), position: slot, hashValue: hashValue)
    }

    @inlinable
    public mutating func move(at slot: Index<Dense.Element>) -> Dense.Element {
        let last = Index<Dense.Element>(
            _unchecked: Ordinal(UInt(bitPattern: Int(bitPattern: indices.count) &- 1))
        )
        precondition(slot == last)
        indices.remove(rank: slot)
        return elements.move(at: slot)
    }

    @inlinable
    public mutating func swapAt(_ i: Index<Dense.Element>, _ j: Index<Dense.Element>) {
        swap(at: i, with: j)
    }
}

extension __HashIndexed where Dense: ~Copyable {

    @inlinable
    public var count: Tagged<Dense.Element, Cardinal> { indices.count }

    @inlinable
    public var isEmpty: Bool { indices.isEmpty }

    @inlinable
    public func position(of element: borrowing Dense.Element) -> Index<Dense.Element>? {
        indices.position(forHash: Hash.Value(_unchecked: element.hashValue), context: element) { position, candidate in
            elements[position] == candidate
        }
    }

    @inlinable
    public func contains(_ element: borrowing Dense.Element) -> Bool {
        if case .some = position(of: element) {
            return true
        }
        return false
    }

    @inlinable
    public mutating func removeAll() {
        var remaining = Int(bitPattern: indices.count)
        while remaining > 0 {
            remaining &-= 1
            _ = elements.move(at: Index<Dense.Element>(_unchecked: Ordinal(UInt(bitPattern: remaining))))
        }
        indices.removeAll(capacity: .kept)
    }
}

extension __HashIndexed where Dense: ~Copyable {

    @inlinable
    package static func rank(_ raw: Int) -> Index<Dense.Element> {
        Index<Dense.Element>(_unchecked: Ordinal(UInt(bitPattern: raw)))
    }

    @inlinable
    package func holds(_ position: Index<Dense.Element>) -> Bool {
        position < indices.count.map(Ordinal.init)
    }

    @inlinable
    package mutating func exchange(_ first: Int, _ second: Int) {
        elements.swapAt(Self.rank(first), Self.rank(second))
        indices.swap(rank: Self.rank(first), with: Self.rank(second))
    }
}

extension __HashIndexed where Dense: ~Copyable {

    @inlinable
    public mutating func swap(at i: Index<Dense.Element>, with j: Index<Dense.Element>) {
        precondition(holds(i) && holds(j))
        guard i != j else { return }
        exchange(Int(bitPattern: i), Int(bitPattern: j))
    }

    @inlinable
    public mutating func move(at source: Index<Dense.Element>, to destination: Index<Dense.Element>) {
        precondition(holds(source) && holds(destination))
        let end = Int(bitPattern: destination)
        var current = Int(bitPattern: source)
        let step = current < end ? 1 : -1
        let bucket = indices[bucketOfRank: source]
        while current != end {
            let next = Self.rank(current &+ step)
            elements.swapAt(Self.rank(current), next)
            indices.place(Self.rank(current), in: indices[bucketOfRank: next])
            current &+= step
        }
        indices.place(destination, in: bucket)
    }

    @inlinable
    public mutating func reverse() {
        var lower = 0
        var upper = Int(bitPattern: indices.count) &- 1
        while lower < upper {
            exchange(lower, upper)
            lower &+= 1
            upper &-= 1
        }
    }

    @inlinable
    public mutating func shuffle(using generator: inout some RandomNumberGenerator) {
        let end = Int(bitPattern: indices.count)
        var current = 0
        while current &+ 1 < end {
            let drawn = Int.random(in: current..<end, using: &generator)
            if drawn != current { exchange(current, drawn) }
            current &+= 1
        }
    }

    @inlinable
    public mutating func sort(
        by areInIncreasingOrder: (borrowing Dense.Element, borrowing Dense.Element) -> Bool
    ) {
        var sources = Swift::Array(0..<Int(bitPattern: indices.count))
        sources.sort { areInIncreasingOrder(elements[Self.rank($0)], elements[Self.rank($1)]) }
        for start in sources.indices {
            var current = start
            while sources[current] != start {
                let source = sources[current]
                exchange(current, source)
                sources[current] = current
                current = source
            }
            sources[current] = current
        }
    }

    @inlinable
    public mutating func partition(
        by belongsInSecondPartition: (borrowing Dense.Element) -> Bool
    ) -> Index<Dense.Element> {
        let end = Int(bitPattern: indices.count)
        var pivot = 0
        var current = 0
        while current < end {
            if !belongsInSecondPartition(elements[Self.rank(current)]) {
                if pivot != current { exchange(pivot, current) }
                pivot &+= 1
            }
            current &+= 1
        }
        return Self.rank(pivot)
    }
}

extension __HashIndexed where Dense: ~Copyable, Dense.Element: Swift::Comparable {

    @inlinable
    public mutating func sort() {
        sort { $0 < $1 }
    }
}

extension __HashIndexed where Dense: ~Copyable {

    @inlinable
    @discardableResult
    public mutating func replace(
        at position: Index<Dense.Element>,
        with element: consuming Dense.Element
    ) -> Dense.Element {
        precondition(holds(position) && elements[position] == element)
        Swift::swap(&elements[position], &element)
        return element
    }

    @inlinable
    @discardableResult
    public mutating func remove(at position: Index<Dense.Element>) -> Dense.Element {
        let last = Self.rank(Int(bitPattern: indices.count) &- 1)
        move(at: position, to: last)
        return move(at: last)
    }

    @inlinable
    public mutating func remove(in bounds: Swift::Range<Index<Dense.Element>>) {
        let end = Int(bitPattern: indices.count)
        var pivot = Int(bitPattern: bounds.lowerBound)
        var current = Int(bitPattern: bounds.upperBound)
        precondition(current <= end)
        guard pivot != current else { return }
        while current < end {
            exchange(pivot, current)
            pivot &+= 1
            current &+= 1
        }
        while current > pivot {
            current &-= 1
            _ = move(at: Self.rank(current))
        }
    }

    @inlinable
    public mutating func removeAll(where shouldBeRemoved: (borrowing Dense.Element) -> Bool) {
        let pivot = partition(by: shouldBeRemoved)
        remove(in: pivot..<indices.count.map(Ordinal.init))
    }
}
