import Affine
import Buffer
import Buffer_Slots
import Cardinal
import Cyclic
import Index
import Memory
import Memory_Small
import Ordinal
import Ownership
public import Property
import Storage
import Store
import Tagged

extension Hash.Table where Element: ~Copyable {

    public enum Remove {}
}

extension Hash.Table.Remove where Element: ~Copyable {

    public typealias View = Property<Hash.Table<Element>.Remove, Hash.Table<Element>>.Inout.Typed<
        Element
    >
}
