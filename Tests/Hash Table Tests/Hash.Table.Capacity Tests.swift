import Cardinal
import Hash_Table
import Index
import Tagged
import Testing

@Suite
struct `Hash.Table.Capacity Tests` {

    @Test(arguments: [UInt(Int.max) / 8, UInt(Int.max) / 3, UInt(Int.max), UInt.max])
    func `a capacity whose planes do not fit in the address space is refused`(members: UInt) {
        #expect(throws: (any Swift.Error).self) {
            _ = try Hash.Table<Int>.Capacity(Tagged<Int, Cardinal>(members))
        }
    }

    @Test
    func `a capacity that fits is kept as asked`() throws {
        let asked = Tagged<Int, Cardinal>(1_000)
        let kept = try Hash.Table<Int>.Capacity(asked).count == asked
        #expect(kept)
    }

    @Test
    func `clamping cuts to the largest capacity whose elements and planes both fit`() throws {
        let most = Hash.Table<Int>.Capacity(clamping: Tagged<Int, Cardinal>(UInt.max)).count
        let buckets = Int(bitPattern: Hash.Table<Int>.capacity(for: most))
        #expect(buckets <= Int.max / MemoryLayout<Int>.stride / 3)
        #expect(Int(bitPattern: most) <= Int.max / MemoryLayout<Int>.stride)
        let again = try Hash.Table<Int>.Capacity(most).count == most
        #expect(again)
        #expect(throws: (any Swift.Error).self) {
            _ = try Hash.Table<Int>.Capacity(Tagged<Int, Cardinal>(UInt(Int(bitPattern: most)) + 1))
        }
    }
}
