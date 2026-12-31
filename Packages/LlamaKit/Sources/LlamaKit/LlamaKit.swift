@_exported import llama

public enum LlamaKit {
    public static var version: String { String(cString: llama_version()) }
}
