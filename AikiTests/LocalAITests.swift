import XCTest
@testable import Aiki

final class LocalAITests: XCTestCase {
    func testCatalogoVerificavel() {
        XCTAssertEqual(ModelCatalog.all.count, 3)
        for m in ModelCatalog.all {
            XCTAssertEqual(m.sha256.count, 64, m.id)
            XCTAssertTrue(m.sha256.allSatisfy { $0.isHexDigit }, m.id)
            XCTAssertGreaterThan(m.bytes, 0, m.id)
            XCTAssertTrue(m.url.absoluteString.contains(m.revision), m.id)
            XCTAssertTrue(m.file.hasSuffix(".gguf"), m.id)
        }
        XCTAssertEqual(ModelCatalog.all[0].id, "qwen3-1.7b-q4km")
        XCTAssertEqual(ModelCatalog.all[0].bytes, 1_282_439_584)
    }
    func testModeloAusenteNaoCompleto() {
        let fake = ModelSpec(id: "fake", name: "Fake", params: "0", quant: "Q4", repo: "a/b",
                             revision: "abc", file: "nao-existe-\(UUID().uuidString).gguf", bytes: 10,
                             sha256: String(repeating: "0", count: 64), license: "MIT", minRAMGB: 1, note: "")
        XCTAssertFalse(ModelStore.isComplete(fake))
        XCTAssertEqual(ModelStore.localBytes(fake), 0)
    }
    func testVerifyFicheiroInexistente() async {
        let fake = ModelCatalog.all[1]
        if !ModelStore.isComplete(fake) {
            let ok = await ModelStore.verify(fake)
            XCTAssertFalse(ok)
        }
    }
}
