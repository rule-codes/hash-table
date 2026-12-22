import Cardinal
public import Index
import Ordinal
import Ownership
import Store
public import Tagged

extension Hash.Table where Element: ~Copyable {

    public struct Bucket: ~Copyable {}
}

extension Hash.Table.Bucket where Element: ~Copyable {

    public typealias Position = Index<Self>

}

extension Hash.Table.Bucket: Swift.Sendable where Element: Swift.Sendable {}
extension Hash.Table.Bucket: Swift.Equatable where Element: Swift.Equatable {}
extension Hash.Table.Bucket: Swift.Hashable where Element: Swift.Hashable {}
