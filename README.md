# hash-table

Use this package when you are building a hashed collection and need the index underneath it.

Class: atom.

Licence: AGPL 3.0 only, or the [commercial licence](https://rule.codes/licence), from €2,000 a year.

## Install

- `.package(url: "https://github.com/rule-codes/hash-table", branch: "main")`
- `.product(name: "Hash Table", package: "hash-table")`
- `.product(name: "Hash Table Indexed", package: "hash-table")`
- `.product(name: "Hash Table Test Support", package: "hash-table")`

Module `Either` here has the same name as the one of pointfreeco/swift-prelude; to use both, write:

`.product(name: "Either", package: "swift-prelude", moduleAliases: ["Either": "PointFreeEither"])`

Module `Storage` here has the same name as the one of supabase/supabase-swift; to use both, write:

`.product(name: "Storage", package: "supabase-swift", moduleAliases: ["Storage": "SupabaseStorage"])`

Module `Tagged` here has the same name as the one of pointfreeco/swift-tagged; to use both, write:

`.product(name: "Tagged", package: "swift-tagged", moduleAliases: ["Tagged": "PointFreeTagged"])`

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
- `Hash.Table.Bucket.Position` (typealias)
- `Hash.Table.Capacity` (typealias)
- `Hash.Table.Position` (typealias)
- `Hash.Table.Protocol` (typealias)
- `__HashTableCapacity` (struct)
- `__HashTableCapacity.Error` (typealias)

### Hash_Table_Indexed

- `Hash.Indexed` (typealias)
- `__HashIndexed` (struct)
- `__HashIndexed.Element` (typealias)

### Hash_Table_Test_Support

- `Hash.Coherence` (enum)
