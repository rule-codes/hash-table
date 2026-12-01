import Hash_Table_Primitive
import Testing

@Suite struct `Hash.Once Tests` {
    final class Counter {
        var hashed = 0
    }

    struct Key: Hashable {
        let name: String
        let counter: Counter

        static func == (first: Self, second: Self) -> Bool { first.name == second.name }

        func hash(into hasher: inout Hasher) {
            counter.hashed += 1
            hasher.combine(0)
        }
    }

    @Test func `a value is hashed once however often it is looked up`() {
        let counter = Counter()
        let key = Hash.Once(Key(name: "a", counter: counter))
        let table = [key: 1]
        #expect(table[key] == 1)
        #expect(table[key] == 1)
        #expect(counter.hashed == 1)
    }

    @Test func `values of one hash are told apart by their content`() {
        let counter = Counter()
        let table = [Hash.Once(Key(name: "a", counter: counter)): 1]
        #expect(table[Hash.Once(Key(name: "b", counter: counter))] == nil)
    }
}
