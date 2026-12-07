import UIKit

extension UIView {
    func hunterFirstSuperview<T: UIView>(matching type: T.Type) -> T? {
        if let view = self as? T {
            return view
        }
        return superview?.hunterFirstSuperview(matching: type)
    }
}
