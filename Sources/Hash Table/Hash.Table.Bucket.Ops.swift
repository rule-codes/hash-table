import Cardinal
import Cyclic
import Index
import Ordinal
import Ownership
public import Property
import Store
import Tagged

extension Hash.Table.Bucket where Element: ~Copyable {
    public enum Ops {}
}

extension Hash.Table.Bucket.Ops where Element: ~Copyable {

    public typealias View = Property<Hash.Table<Element>.Bucket.Ops, Hash.Table<Element>>.Inout
        .Typed<Element>
}
