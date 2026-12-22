# hash-table

Use this package when you are building a hashed collection and need the index underneath it.

Class: atom.

Licence: AGPL 3.0 only, or the [commercial licence](https://rule.codes/licence), from €1,000 a year.

## Install

- `.package(url: "https://github.com/rule-codes/hash-table", branch: "main")`
- `.product(name: "Hash Table", package: "hash-table")`
- `.product(name: "Hash Table Indexed", package: "hash-table")`
- `.product(name: "Hash Table Test Support", package: "hash-table")`

## Products

- `Hash Table` (library)
- `Hash Table Indexed` (library)
- `Hash Table Test Support` (library)

## Platforms

- macOS 27
- iOS 27
- tvOS 27
- watchOS 27
- visionOS 27

## Interface

### Hash_Table

- `Hash.Table` (struct)
- `Hash.Table.Bucket` (struct)
- `Hash.Table.Bucket.Ops` (enum)
- `Hash.Table.Bucket.Ops.View` (typealias)
- `Hash.Table.Bucket.Position` (typealias)
- `Hash.Table.ForEach` (enum)
- `Hash.Table.ForEach.View` (typealias)
- `Hash.Table.Position` (typealias)
- `Hash.Table.Positions` (enum)
- `Hash.Table.Positions.View` (typealias)
- `Hash.Table.Protocol` (typealias)
- `Hash.Table.Remove` (enum)
- `Hash.Table.Remove.View` (typealias)

### Hash_Table_Indexed

- `Hash.Indexed` (typealias)
- `__HashIndexed` (struct)
- `__HashIndexed.Element` (typealias)

### Hash_Table_Test_Support

- `Hash.Coherence` (enum)
