import Foundation
import Testing
@testable import KeySwapper

struct ProfileTests {
    let k = HIDKeys.kb

    @Test func setMappingReplacesExistingMapping() {
        var profile = Profile(name: "Test")
        profile.setMapping(k(0x39), k(0x29))
        profile.setMapping(k(0x39), k(0xE0))
        #expect(profile.mappings == [KeyMapping(src: k(0x39), dst: k(0xE0))])
    }

    @Test func mappingAKeyToItselfRemovesIt() {
        var profile = Profile(name: "Test")
        profile.setMapping(k(0x39), k(0x29))
        profile.setMapping(k(0x39), k(0x39))
        #expect(profile.mappings.isEmpty)
    }

    @Test func swappingAgainReleasesTheOldPartner() {
        var profile = Profile(name: "Test")
        profile.swapKeys(k(0x04), k(0x05))  // A ↔ B
        profile.swapKeys(k(0x04), k(0x06))  // A ↔ C
        #expect(Set(profile.mappings) == [KeyMapping(src: k(0x04), dst: k(0x06)), KeyMapping(src: k(0x06), dst: k(0x04))])
    }

    @Test func swappingKeepsOneWayMappings() {
        var profile = Profile(name: "Test")
        profile.setMapping(k(0x39), k(0x04))  // Caps Lock → A
        profile.swapKeys(k(0x04), k(0x05))    // A ↔ B
        #expect(profile.mappings.contains(KeyMapping(src: k(0x39), dst: k(0x04))))
        #expect(profile.mappings.count == 3)
    }

    @Test func newProfilesStartDisabled() {
        #expect(!Profile(name: "Test").enabled)
    }

    @Test func templatesApplyTheirMappings() throws {
        let template = try #require(Profile.templates.first { $0.name == "Caps Lock ↔ Escape" })
        let profile = Profile(template: template)
        #expect(Set(profile.mappings) == [KeyMapping(src: k(0x39), dst: k(0x29)), KeyMapping(src: k(0x29), dst: k(0x39))])
    }

    @Test func emptyTemplateGetsAGenericName() throws {
        let template = try #require(Profile.templates.first { $0.name == "Empty" })
        #expect(Profile(template: template).name == "New Mapping")
    }

    @Test func undrawnMappedKeysStayVisible() {
        var profile = Profile(name: "Test")
        profile.shape = KeyboardShape(iso: false, apple: false)
        profile.setMapping(k(0x39), k(0x68))  // Caps Lock → F13, which the layout does not draw
        #expect(profile.visibleAddedKeys == [k(0x68)])
    }

    @Test func removingAnAddedKeyRemovesItsMappings() {
        var profile = Profile(name: "Test")
        profile.addedKeys = [k(0x68)]
        profile.setMapping(k(0x39), k(0x68))
        profile.setMapping(k(0x29), k(0x39))
        profile.removeAddedKey(k(0x68))
        #expect(profile.addedKeys.isEmpty)
        #expect(profile.mappings == [KeyMapping(src: k(0x29), dst: k(0x39))])
    }

    @Test func decodesProfilesSavedByOlderVersions() throws {
        let json = #"{"id": "6F9619FF-8B86-D011-B42D-00C04FC964FF", "name": "Old", "layout": "iso"}"#
        let profile = try JSONDecoder().decode(Profile.self, from: Data(json.utf8))
        #expect(profile.name == "Old")
        #expect(profile.layoutID == "com.apple.keylayout.British-PC")
        #expect(profile.shape == KeyboardShape(iso: true, apple: false))
        #expect(profile.enabled)
        #expect(profile.target == .allKeyboards)
        #expect(profile.mappings.isEmpty)
    }

    @Test func roundTripsThroughJSON() throws {
        var profile = Profile(name: "Round trip")
        profile.target = .device(DeviceRef(vendorID: 0x05AC, productID: 0x0342, name: "Internal"))
        profile.layoutID = "com.apple.keylayout.Portuguese"
        profile.shape = KeyboardShape(iso: true, apple: true)
        profile.setMapping(k(0xE2), k(0xE3))
        let decoded = try JSONDecoder().decode(Profile.self, from: JSONEncoder().encode(profile))
        #expect(decoded == profile)
    }
}

struct ModelTests {
    @Test(arguments: [
        ("en_US", "com.apple.keylayout.US", KeyboardShape(iso: false, apple: false)),
        ("ansi", "com.apple.keylayout.US", KeyboardShape(iso: false, apple: false)),
        ("en_UK", "com.apple.keylayout.British-PC", KeyboardShape(iso: true, apple: false)),
        ("iso", "com.apple.keylayout.British-PC", KeyboardShape(iso: true, apple: false)),
        ("pt_PT", "com.apple.keylayout.Portuguese", KeyboardShape(iso: true, apple: false)),
        ("pt_PT_apple", "com.apple.keylayout.Portuguese", KeyboardShape(iso: true, apple: true)),
        ("nonsense", "com.apple.keylayout.US", KeyboardShape(iso: false, apple: false)),
    ])
    func migratesBuiltInLayouts(legacy: String, layoutID: String, shape: KeyboardShape) throws {
        let json = #"{"id": "6F9619FF-8B86-D011-B42D-00C04FC964FF", "name": "Old", "layout": "\#(legacy)"}"#
        let profile = try JSONDecoder().decode(Profile.self, from: Data(json.utf8))
        #expect(profile.layoutID == layoutID)
        #expect(profile.shape == shape)
    }

    @Test func deviceIdentityIgnoresName() {
        let a = DeviceRef(vendorID: 0x258A, productID: 0x0049, name: "RK61")
        let b = DeviceRef(vendorID: 0x258A, productID: 0x0049, name: "RK61 (Bluetooth)")
        #expect(a == b)
        #expect(Set([a, b]).count == 1)
        #expect(a.idString == "258A:0049")
    }

    @Test func hidKeyUsagesAreUnique() {
        let usages = HIDKeys.all.map(\.usage)
        #expect(Set(usages).count == usages.count)
    }

    @Test func unknownUsagesGetAHexLabel() {
        #expect(HIDKeys.key(0x7_0000_00F0).label == "0x7000000F0")
    }
}
