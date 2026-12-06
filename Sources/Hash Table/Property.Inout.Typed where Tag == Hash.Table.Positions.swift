public import Cardinal
public import Index
public import Ordinal
public import Ownership
public import Property
import Store
public import Tagged

extension Property.Inout.Typed
where Tag == Hash.Table<Element>.Positions, Base == Hash.Table<Element>, Element: ~Copyable {

    @inlinable
    public mutating func decrement(after removedPosition: Index<Element>) {
        var rankRaw = Int(bitPattern: removedPosition) &+ 1
        let endRaw = Int(bitPattern: base.value._count)
        while rankRaw <= endRaw {
            let rank = Index<Element>(_unchecked: Ordinal(UInt(bitPattern: rankRaw)))
            let bucket = base.value[bucketOfRank: rank]
            let lowered = Index<Element>(_unchecked: Ordinal(UInt(bitPattern: rankRaw &- 1)))
            base.value[position: bucket] = lowered
            base.value[bucketOfRank: lowered] = bucket
            rankRaw &+= 1
        }
    }
}
