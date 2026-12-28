import Foundation
let en = Locale(identifier: "en"), ar = Locale(identifier: "ar")
for r in Locale.Region.isoRegions where r.identifier.count == 2 {
  let c = r.identifier
  print("\(c)\t\(en.localizedString(forRegionCode: c) ?? "")\t\(ar.localizedString(forRegionCode: c) ?? "")")
}
