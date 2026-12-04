import Cardinal
import Index
import Ordinal
import Ownership
import Store
import Tagged

extension Hash.Table where Element: ~Copyable {

    /// The tag of `bucket`, the probe of the table: the bucket a hash starts at and the bucket after a bucket.
    public enum Probe {}
}
