public import Span

extension __HashIndexed: Span.`Protocol` where Dense: Span.`Protocol`, Dense: ~Copyable {

    @inlinable
    public var span: Swift::Span<Dense.Element> {
        @_lifetime(borrow self)
        borrowing get {
            elements.span
        }
    }
}

extension __HashIndexed where Dense: Span.`Protocol`, Dense: ~Copyable {

    @inlinable
    public func forEach(_ body: (borrowing Dense.Element) -> Void) {
        let span = elements.span
        for index in span.indices {
            body(span[index])
        }
    }
}
