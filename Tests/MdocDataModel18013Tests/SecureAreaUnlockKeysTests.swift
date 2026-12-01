import Foundation
#if canImport(CryptoKit)
import CryptoKit
#else
import Crypto
#endif
import Testing
@testable import MdocDataModel18013

struct SecureAreaUnlockKeysTests {
    @Test func defaultUnlocksEachKeyBatchSeparately() async throws {
        let area: any SecureArea = SingleUnlockSecureArea()
        let unlockData = try await area.unlockKeys(keyIndexes: ["b": 2, "a": 0])
        #expect(unlockData == ["a": Data("a".utf8), "b": Data("b".utf8)])
        #expect(await (area as! SingleUnlockSecureArea).unlockedIds == ["a", "b"])
    }

    @Test func defaultReturnsNoDataWhenTheSecureAreaHasNoUnlock() async throws {
        let area: any SecureArea = InMemoryP256SecureArea(storage: DummySecureKeyStorage())
        #expect(try await area.unlockKeys(keyIndexes: ["a": 0]).isEmpty)
    }

    @Test func secureAreaCanUnlockAllKeysInOneCall() async throws {
        let area: any SecureArea = BatchUnlockSecureArea()
        let unlockData = try await area.unlockKeys(keyIndexes: ["a": 0, "b": 2])
        #expect(unlockData == ["a": Data("token".utf8), "b": Data("token".utf8)])
        let recorded = area as! BatchUnlockSecureArea
        #expect(await recorded.unlockCalls == [["a": 0, "b": 2]])
        #expect(await recorded.unlockedIds.isEmpty)
    }
}

/// Unlocks one key batch for each call.
private actor SingleUnlockSecureArea: SecureArea, UnlockTestSecureArea {
    static let supportedEcCurves: [CoseEcCurve] = [.P256]
    var unlockedIds = [String]()
    nonisolated static func create(storage: any SecureKeyStorage) -> Self { .init() }
    func unlockKey(id: String) async throws -> Data? {
        unlockedIds.append(id)
        return Data(id.utf8)
    }
}

/// Unlocks all the given key batches in one call.
private actor BatchUnlockSecureArea: SecureArea, UnlockTestSecureArea {
    static let supportedEcCurves: [CoseEcCurve] = [.P256]
    var unlockedIds = [String]()
    var unlockCalls = [[String: Int]]()
    nonisolated static func create(storage: any SecureKeyStorage) -> Self { .init() }
    func unlockKey(id: String) async throws -> Data? {
        unlockedIds.append(id)
        return nil
    }
    func unlockKeys(keyIndexes: [String: Int]) async throws -> [String: Data] {
        unlockCalls.append(keyIndexes)
        return keyIndexes.mapValues { _ in Data("token".utf8) }
    }
}

/// The key operations are not necessary for the unlock tests.
private protocol UnlockTestSecureArea: SecureArea {}
extension UnlockTestSecureArea {
    func createKeyBatch(id: String, credentialOptions: CredentialOptions, keyOptions: KeyOptions?) async throws -> [CoseKey] { throw SecureAreaError("Not supported") }
    func getPublicKey(id: String, index: Int, curve: CoseEcCurve) async throws -> CoseKey { throw SecureAreaError("Not supported") }
    func deleteKeyBatch(id: String, startIndex: Int, batchSize: Int) async throws {}
    func deleteKeyInfo(id: String) async throws {}
    func signature(id: String, index: Int, algorithm: SigningAlgorithm, dataToSign: Data, unlockData: Data?, authenticationContext: ThreadSafeAuthContext) async throws -> Data { throw SecureAreaError("Not supported") }
    func keyAgreement(id: String, index: Int, publicKey: CoseKey, unlockData: Data?, authenticationContext: ThreadSafeAuthContext) async throws -> SharedSecret { throw SecureAreaError("Not supported") }
    func getStorage() async -> any SecureKeyStorage { DummySecureKeyStorage() }
}
