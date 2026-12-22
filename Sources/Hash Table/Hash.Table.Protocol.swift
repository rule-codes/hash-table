import Cardinal
import Index
import Ordinal
import Ownership
import Store
public import Tagged

public protocol __HashTableProtocol: ~Copyable {

    associatedtype Position

    borrowing func position(
        forHash hashValue: Hash.Value,
        equals: (Position) -> Bool
    ) -> Position?

    borrowing func position<Context: ~Copyable>(
        forHash hashValue: Hash.Value,
        context: borrowing Context,
        equals: (Position, borrowing Context) -> Bool
    ) -> Position?
}

extension Hash.Table where Element: ~Copyable {

    public typealias `Protocol` = __HashTableProtocol
}
