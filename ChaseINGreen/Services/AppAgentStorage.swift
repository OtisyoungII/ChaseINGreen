import Foundation
import CryptoKit
import LocalAuthentication

struct AppAgentStorage {
    struct Saved: Codable {
        let pair: AppAgentPair
        let binding: Data
    }
    private struct Envelope: Codable {
        let device, peer, ciphertext: Data
    }
    private typealias Device = SecureEnclave.P256.KeyAgreement.PrivateKey
    private let context: Data
    private let file: URL
    static var available: Bool { SecureEnclave.isAvailable }

    init(owner:String, alias:String, root:URL = .applicationSupportDirectory) throws {
        guard !owner.isEmpty, !alias.isEmpty, alias.count <= 60 else { throw AgentFailure.invalid }
        context = try JSONEncoder().encode(["app-agent-v1","crypto_com_app",owner,alias])
        let name = SHA256.hash(data:context).map { String(format:"%02x",$0) }.joined()
        file = root.appending(path:"AppAgentConnections").appending(path:name+".sealed")
    }
    var exists: Bool { FileManager.default.fileExists(atPath:file.path) }
    private func noUI() -> LAContext {
        let c = LAContext()
        c.interactionNotAllowed = true
        return c
    }
    private func derive(_ device:Device, _ peer:Data) throws -> SymmetricKey {
        let point = try P256.KeyAgreement.PublicKey(x963Representation:peer)
        return try device.sharedSecretFromKeyAgreement(with:point)
            .hkdfDerivedSymmetricKey(using:SHA256.self,salt:context,sharedInfo:Data("ChaseINGreen.AppAgent.v1".utf8),outputByteCount:32)
    }
    func save(_ value:Saved) throws {
        guard Self.available, !exists, value.pair.valid, value.binding.count == 32 else { throw AgentFailure.persistence }
        let device = try Device(authenticationContext:noUI())
        let peer = P256.KeyAgreement.PrivateKey().publicKey.x963Representation
        let data = try JSONEncoder().encode(value)
        let sealed = try AES.GCM.seal(data,using:derive(device,peer),authenticating:context)
        guard let ciphertext = sealed.combined else { throw AgentFailure.persistence }
        let envelope = Envelope(device:device.dataRepresentation,peer:peer,ciphertext:ciphertext)
        guard try decrypt(envelope) == data else { throw AgentFailure.persistence }
        var directory = file.deletingLastPathComponent()
        try FileManager.default.createDirectory(at:directory,withIntermediateDirectories:true,attributes:[.posixPermissions:0o700])
        var options = URLResourceValues()
        options.isExcludedFromBackup = true
        try directory.setResourceValues(options)
        try JSONEncoder().encode(envelope).write(to:file,options:.withoutOverwriting)
    }
    private func decrypt(_ value:Envelope) throws -> Data {
        let device = try Device(dataRepresentation:value.device,authenticationContext:noUI())
        return try AES.GCM.open(AES.GCM.SealedBox(combined:value.ciphertext),
                                using:derive(device,value.peer),authenticating:context)
    }
    func load() throws -> Saved {
        let envelope = try JSONDecoder().decode(Envelope.self,from:Data(contentsOf:file))
        return try JSONDecoder().decode(Saved.self,from:decrypt(envelope))
    }
}
