import XCTest
@testable import VANTAStudio

final class DeviceModelCatalogTests: XCTestCase {
    func testKnownIPhoneIdentifiersResolveToMarketingNames() {
        XCTAssertEqual(DeviceModelCatalog.name(for: "iPhone12,1"), "iPhone 11")
        XCTAssertEqual(DeviceModelCatalog.name(for: "iPhone18,4"), "iPhone Air")
    }

    func testKnownIPadIdentifiersResolveToMarketingNames() {
        XCTAssertEqual(DeviceModelCatalog.name(for: "iPad14,3"), "iPad Pro 11-inch (4th generation)")
        XCTAssertEqual(DeviceModelCatalog.name(for: "iPad19,1"), "iPad mini (A20 Pro)")
    }

    func testUnknownIdentifierIsNotGuessed() {
        XCTAssertNil(DeviceModelCatalog.name(for: "iPhone99,99"))
    }

    func testCatalogIdentifiersAreUnique() {
        let identifiers = DeviceModelCatalog.entries.map(\.identifier)
        XCTAssertEqual(Set(identifiers).count, identifiers.count)
    }
}
