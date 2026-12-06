import Cardinal
import Index
import Ordinal
import Ownership
public import Property
import Store
import Tagged

extension Hash.Table where Element: ~Copyable {

    public enum ForEach {}
}

extension Hash.Table.ForEach where Element: ~Copyable {

    public typealias View = Property<Hash.Table<Element>.ForEach, Hash.Table<Element>>.Inout.Typed<
        Element
    >
}
