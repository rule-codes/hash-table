public import Cardinal
public import Index
public import Ordinal
public import Ownership
public import Property
import Store
public import Tagged

extension Hash.Table.ForEach where Element: ~Copyable {

    public typealias View = Property<Hash.Table<Element>.ForEach, Hash.Table<Element>>.Inout.Typed<
        Element
    >
}

extension Hash.Table where Element: ~Copyable {

    @inlinable
    public var forEach: ForEach.View {
        mutating _read {
            yield.init(&self)
        }
    }
}

extension Property.Inout.Typed
where Tag == Hash.Table<Element>.ForEach, Base == Hash.Table<Element>, Element: ~Copyable {

    @inlinable
    public func occupied(_ body: (Hash.Table<Element>.Bucket.Position, Index<Element>) -> Void) {
        let cap = Int(bitPattern: base.value.capacity)
        var raw = 0
        while raw < cap {
            let bucket = Hash.Table<Element>.Bucket.Position(_unchecked: Ordinal(UInt(bitPattern: raw)))
            let hash = base.value[hash: bucket]
            if hash != Hash.Table<Element>.empty {
                let position = base.value[position: bucket]
                body(bucket, position)
            }
            raw &+= 1
        }
    }
}
