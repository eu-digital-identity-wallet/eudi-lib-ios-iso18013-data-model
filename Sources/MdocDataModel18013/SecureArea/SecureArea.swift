/*
Copyright (c) 2026 European Commission

Licensed under the Apache License, Version 2.0 (the "License");
you may not use this file except in compliance with the License.
You may obtain a copy of the License at

    http://www.apache.org/licenses/LICENSE-2.0

Unless required by applicable law or agreed to in writing, software
distributed under the License is distributed on an "AS IS" BASIS,
WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
See the License for the specific language governing permissions and
limitations under the License.
*/
import Foundation
#if canImport(CryptoKit)
import CryptoKit
#else
import Crypto
#endif
#if canImport(Security)
import Security
#endif

// Abstraction of a secure area for performing cryptographic operations
// 2 default iOS secure areas will be provided (SecureEnclave, Software)
public protocol SecureArea: Actor {
    /// name of the secure area. Used to lookup an instance in the registry of secure-areas
    static var name: String { get }
    /// default Elliptic Curve type for the secure area
    static var defaultEcCurve: CoseEcCurve { get }
    // supported Elliptic Curve types for the secure area
    static var supportedEcCurves: [CoseEcCurve] { get }
    /// initialize with a secure-key storage object
    nonisolated static func create(storage: any SecureKeyStorage) -> Self
    /// make an array of keys and return the public keys
    /// The public keys are passed to the Open4VCI module
    func createKeyBatch(id: String, credentialOptions: CredentialOptions, keyOptions: KeyOptions?) async throws -> [CoseKey]
    /// get the public key at an index
    func getPublicKey(id: String, index: Int, curve: CoseEcCurve) async throws -> CoseKey
    /// unlock key and return unlock data
    func unlockKey(id: String) async throws -> Data?
    /// unlock one key of each given key batch in one call. `keyIndexes` gives the index of the key to use for each key batch id.
    /// Returns the unlock data for each key batch id. A secure area that authenticates the user can do it one time for all the keys.
    func unlockKeys(keyIndexes: [String: Int]) async throws -> [String: Data]
    /// delete key with id
    func deleteKeyBatch(id: String, startIndex: Int, batchSize: Int) async throws
    /// delete key info
    func deleteKeyInfo(id: String) async throws
    /// compute signature, return raw representation
    /// compute signature using a reusable local authentication context when supported
    func signature(id: String, index: Int, algorithm: SigningAlgorithm, dataToSign: Data, unlockData: Data?, authenticationContext: ThreadSafeAuthContext) async throws -> Data
    /// make key-agreement (shared secret) with other public key (used for encryption and mac computations)
    /// uses a reusable local authentication context when the private key requires user presence
    func keyAgreement(id: String, index: Int, publicKey: CoseKey, unlockData: Data?, authenticationContext: ThreadSafeAuthContext) async throws -> SharedSecret
    /// returns information about the key with the given id and the curve of the key
    func getInfoAndCurve(id: String) async throws -> ([String:Data], CoseEcCurve)
    /// returns information about the key with the given id
    func getKeyBatchInfo(id: String) async throws -> KeyBatchInfo
    /// return the storage instance
    func getStorage() async -> any SecureKeyStorage
    /// default signing algorithm for the speicified curve
    func defaultSigningAlgorithm(ecCurve: CoseEcCurve) -> SigningAlgorithm
}

extension SecureArea {
    /// default Elliptic Curve type
    public static var defaultEcCurve: CoseEcCurve { .P256 }
    /// default name
    public static var name: String { String(describing: Self.self).replacingOccurrences(of: "SecureArea", with: "") }
    // by default do nothing. For secure enclave or keychain keys, the system will handle unlocking
    public func unlockKey(id: String) async throws -> Data? {
        logger.debug("Using default secure-area key unlock")
        return nil
    }
    // by default unlock each key batch separately
    public func unlockKeys(keyIndexes: [String: Int]) async throws -> [String: Data] {
        var unlockData = [String: Data]()
        for id in keyIndexes.keys.sorted() { unlockData[id] = try await unlockKey(id: id) }
        return unlockData
    }
    public func defaultSigningAlgorithm(ecCurve: CoseEcCurve) -> SigningAlgorithm { ecCurve.defaultSigningAlgorithm }

    public func getInfoAndCurve(id: String) async throws -> ([String:Data], CoseEcCurve) {
        let storage = await getStorage()
        let keyInfoDict = try await storage.readKeyInfo(id: id)
		let keyDescriptionKey = kSecAttrDescription as String
		guard let jwkNameData = keyInfoDict[keyDescriptionKey],
			  let jwkName = String(data: jwkNameData, encoding: .utf8)
		else { throw SecureAreaError("Key info description not found") }
        let curve = try CoseEcCurve.fromJwkName(jwkName)
        return (keyInfoDict, curve)
    }
    /// returns information about the key with the given key
    public func getKeyBatchInfo(id: String) async throws -> KeyBatchInfo {
        let storage = await getStorage()
        let keyInfoDict = try await storage.readKeyInfo(id: id)
		let keyInfoDataKey = kSecValueData as String
		guard let keyInfoData = keyInfoDict[keyInfoDataKey] else { throw SecureAreaError("Key info not found") }
        guard let keyInfo = KeyBatchInfo(from: keyInfoData) else { throw SecureAreaError("Key info wrong format") }
        return keyInfo
    }

    public func updateKeyBatchInfo(id: String, keyIndex: Int) async throws -> KeyBatchInfo {
        let storage = await getStorage()
        let keyInfoDict = try await storage.readKeyInfo(id: id)
        let keyInfoDataKey = kSecValueData as String
        let keyDescriptionKey = kSecAttrDescription as String
        guard let keyInfoData = keyInfoDict[keyInfoDataKey] else { throw SecureAreaError("Key info not found") }
        guard let kbi = KeyBatchInfo(from: keyInfoData) else { throw SecureAreaError("Key info wrong format") }
        let newKbi = KeyBatchInfo(previous: kbi, keyIndex: keyIndex)
        let previousDescriptionData = keyInfoDict[keyDescriptionKey] ?? Data()
        let updatedKeyInfoData = newKbi.toData() ?? Data()
        let updatedKeyInfoDictionary = [
            keyInfoDataKey: updatedKeyInfoData,
            keyDescriptionKey: previousDescriptionData,
        ]
        try await storage.writeKeyInfo(id: id, dict: updatedKeyInfoDictionary)
        return newKbi
    }
}


