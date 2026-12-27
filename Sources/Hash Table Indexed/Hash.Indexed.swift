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
            precondition(holds(slot))
            yield elements[slot]
        }
        _modify {
            precondition(holds(slot))
            let former = Hash.Value(_unchecked: elements[slot].hashValue)
            defer { reindex(slot, from: former) }
            yield &elements[slot]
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
        precondition(holds(slot) && slot == Self.rank(Int(bitPattern: indices.count) &- 1))
        indices.remove(rank: slot)
        return elements.move(at: slot)
    }

    @inlinable
    public mutating func swapAt(_ i: Index<Dense.Element>, _ j: Index<Dense.Element>) {
        precondition(holds(i) && holds(j))
        exchange(Int(bitPattern: i), Int(bitPattern: j))
    }
}

extension __HashIndexed where Dense: ~Copyable {

    @inlinable
    public var count: Tagged<Dense.Element, Cardinal> { indices.count }

    @inlinable
    public var isEmpty: Bool { indices.isEmpty }

    @inlinable
    public func position(of element: borrowing Dense.Element) -> Index<Dense.Element>? {
        position(matching: Hash.Value(_unchecked: element.hashValue), context: element) { $0 == $1 }
    }

    @inlinable
    public func position<Context: ~Copyable>(
        matching hashValue: Hash.Value,
        context: borrowing Context,
        equals: (borrowing Dense.Element, borrowing Context) -> Bool
    ) -> Index<Dense.Element>? {
        indices.position(forHash: hashValue, context: context) { position, context in
            equals(elements[position], context)
        }
    }

    @inlinable
    public func contains(_ element: borrowing Dense.Element) -> Bool {
        position(of: element) != nil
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
        guard first != second else { return }
        elements.swapAt(Self.rank(first), Self.rank(second))
        indices.swap(rank: Self.rank(first), with: Self.rank(second))
    }

    @inlinable
    package func repeats(_ slot: Index<Dense.Element>, hashValue: Hash.Value) -> Bool {
        indices.contains(forHash: hashValue, context: slot) { position, slot in
            position != slot && elements[position] == elements[slot]
        }
    }

    @inlinable
    package mutating func reindex(_ slot: Index<Dense.Element>, from former: Hash.Value) {
        let current = Hash.Value(_unchecked: elements[slot].hashValue)
        precondition(!repeats(slot, hashValue: current))
        guard current != former else { return }
        indices.remove(rank: slot)
        indices.insert(_unchecked: (), position: slot, hashValue: current)
    }

    @inlinable
    package mutating func truncate(to pivot: Int) {
        var current = Int(bitPattern: indices.count)
        while current > pivot {
            current &-= 1
            _ = move(at: Self.rank(current))
        }
    }
}

extension __HashIndexed where Dense: ~Copyable {

    @inlinable
    public mutating func swap(at i: Index<Dense.Element>, with j: Index<Dense.Element>) -> Bool {
        guard holds(i), holds(j) else { return false }
        exchange(Int(bitPattern: i), Int(bitPattern: j))
        return true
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
        let last = Int(bitPattern: indices.count) &- 1
        var current = 0
        while current < last {
            exchange(current, Int.random(in: current...last, using: &generator))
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
                exchange(pivot, current)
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
    ) -> Dense.Element? {
        guard holds(position), elements[position] == element else { return nil }
        Swift::swap(&elements[position], &element)
        return element
    }

    @inlinable
    public mutating func remove(in bounds: Swift::Range<Index<Dense.Element>>) -> Bool {
        let end = Int(bitPattern: indices.count)
        var pivot = Int(bitPattern: bounds.lowerBound)
        guard bounds.upperBound <= indices.count.map(Ordinal.init) else { return false }
        for current in stride(from: Int(bitPattern: bounds.upperBound), to: end, by: 1) {
            exchange(pivot, current)
            pivot &+= 1
        }
        truncate(to: pivot)
        return true
    }

    @inlinable
    public mutating func removeAll(where shouldBeRemoved: (borrowing Dense.Element) -> Bool) {
        truncate(to: Int(bitPattern: partition(by: shouldBeRemoved)))
    }
}
