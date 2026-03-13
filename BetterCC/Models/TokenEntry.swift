import Foundation

/// A single token usage record parsed from a Claude session JSONL file.
/// Field names mirror the actual JSONL `message.usage` object (snake_case → camelCase).
struct TokenEntry: Sendable {
    let timestamp: Date
    let sessionId: String
    let model: String

    // Actual field names from JSONL: input_tokens, output_tokens,
    // cache_creation_input_tokens, cache_read_input_tokens
    let inputTokens: Int
    let outputTokens: Int
    let cacheCreationTokens: Int
    let cacheReadTokens: Int

    /// Tokens counted toward usage quota (output_tokens NOT included per research).
    var quotaTokens: Int { inputTokens + cacheCreationTokens + cacheReadTokens }

    /// All tokens combined (for display purposes)
    var totalTokens: Int { inputTokens + outputTokens + cacheCreationTokens + cacheReadTokens }
}
