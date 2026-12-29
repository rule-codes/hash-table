public import Cardinal
public import Memory
public import Memory_Small
public import Storage
public import Tagged

@_documentation(visibility: public)
@frozen
public struct __HashTableCapacity<Element: ~Copyable>: Equatable, Hashable {

    public let count: Tagged<Element, Cardinal>

    @inlinable
    internal init(fitting count: Tagged<Element, Cardinal>) {
        self.count = count
    }
}

extension Hash.Table where Element: ~Copyable {

    public typealias Capacity = __HashTableCapacity<Element>
}

extension __HashTableCapacity where Element: ~Copyable {

    public typealias Error = Storage<Memory.Allocator<Memory.Small<0>>>.Contiguous<Element>.Error

    @inlinable
    internal static var most: Tagged<Element, Cardinal> {
        let words = UInt(Int.max) / UInt(MemoryLayout<Int>.stride)
        let buckets = UInt(1) << (UInt.bitWidth &- 1 &- (words / 3).leadingZeroBitCount)
        let elements = UInt(Int.max) / UInt(MemoryLayout<Element>.stride)
        return Tagged<Element, Cardinal>(Swift::min(buckets / 10 &* 7, elements))
    }

    @inlinable
    public init(_ count: Tagged<Element, Cardinal>) throws(Self.Error) {
        guard count <= Self.most else {
            throw .overflow(capacity: Int(bitPattern: count), stride: MemoryLayout<Element>.stride)
        }
        self.init(fitting: count)
    }

    @inlinable
    public init(clamping count: Tagged<Element, Cardinal>) {
        self.init(fitting: Swift::min(count, Self.most))
    }
}
