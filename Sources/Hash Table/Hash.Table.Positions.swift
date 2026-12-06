import Cardinal
import Index
import Ordinal
import Ownership
public import Property
import Store
import Tagged

extension Hash.Table where Element: ~Copyable {

    public enum Positions {}
}

extension Hash.Table.Positions where Element: ~Copyable {

    public typealias View = Property<Hash.Table<Element>.Positions, Hash.Table<Element>>.Inout
        .Typed<Element>
}
