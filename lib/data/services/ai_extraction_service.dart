import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;

class AiParsingException implements Exception {
  final String message;
  AiParsingException(this.message);

  @override
  String toString() => 'AiParsingException: $message';
}

class StructuredDataDTO {
  final String itemName;
  final double totalAmount;
  final String currency;
  final double advancePaid;
  final double balanceDue;
  final String? unit;
  final double? quantity;
  final String? dueDate;
  final double? interestRate;
  final double? principalAmount;

  StructuredDataDTO({
    required this.itemName,
    required this.totalAmount,
    required this.currency,
    required this.advancePaid,
    required this.balanceDue,
    this.unit,
    this.quantity,
    this.dueDate,
    this.interestRate,
    this.principalAmount,
  });

  factory StructuredDataDTO.fromJson(Map<String, dynamic> json) {
    final itemName =
        _parseString(json, ['item_name', 'itemName', 'item']) ?? 'Unknown Item';
    final currency = _parseString(json, ['currency'])?.toUpperCase() ?? 'CDF';
    final totalAmount =
        _parseDouble(json, ['total_amount', 'totalAmount', 'amount']) ?? 0.0;
    final advancePaid =
        _parseDouble(json, ['advance_paid', 'advancePaid']) ?? 0.0;
    final balanceDue = _parseDouble(json, ['balance_due', 'balanceDue']) ?? 0.0;
    final dueDate = _parseDueDate(json, ['due_date', 'dueDate']);
    final interestRate = _parseInterest(
      _getValue(json, ['interest_rate', 'interestRate']),
    );
    final principalAmount = _parseDouble(json, [
      'principal_amount',
      'principalAmount',
    ]);
    final unit = _parseString(json, ['unit']);
    final quantity = _parseDouble(json, ['quantity']);

    return StructuredDataDTO(
      itemName: itemName,
      totalAmount: totalAmount,
      currency: currency,
      advancePaid: advancePaid,
      balanceDue: balanceDue,
      unit: unit,
      quantity: quantity,
      dueDate: dueDate,
      interestRate: interestRate,
      principalAmount: principalAmount,
    );
  }

  static dynamic _getValue(Map<String, dynamic> json, List<String> keys) {
    for (final key in keys) {
      if (json.containsKey(key)) {
        return json[key];
      }
    }
    return null;
  }

  static String? _parseString(Map<String, dynamic> json, List<String> keys) {
    final value = _getValue(json, keys);
    if (value == null) return null;
    return value.toString().trim().isEmpty ? null : value.toString().trim();
  }

  static double? _parseDouble(Map<String, dynamic> json, List<String> keys) {
    final value = _getValue(json, keys);
    if (value == null) return null;
    if (value is num) return value.toDouble();
    if (value is String) {
      final normalized = value.replaceAll(',', '').trim();
      return double.tryParse(normalized);
    }
    return null;
  }

  static String? _parseDueDate(Map<String, dynamic> json, List<String> keys) {
    final value = _getValue(json, keys);
    if (value == null) return null;

    if (value is num) {
      final intVal = value.toInt();
      if (intVal > 1000000000000000) {
        return DateTime.fromMicrosecondsSinceEpoch(intVal).toIso8601String();
      }
      if (intVal > 1000000000000) {
        return DateTime.fromMillisecondsSinceEpoch(intVal).toIso8601String();
      }
      return null;
    }

    if (value is String) {
      final parsed = DateTime.tryParse(value);
      if (parsed != null) {
        return parsed.toIso8601String();
      }

      final numeric = double.tryParse(value.replaceAll(',', '').trim());
      if (numeric != null) {
        final intVal = numeric.toInt();
        if (intVal > 1000000000000000) {
          return DateTime.fromMicrosecondsSinceEpoch(intVal).toIso8601String();
        }
        if (intVal > 1000000000000) {
          return DateTime.fromMillisecondsSinceEpoch(intVal).toIso8601String();
        }
      }
    }

    return null;
  }

  static double? _parseInterest(dynamic value) {
    if (value == null) return null;
    if (value is num) {
      final parsed = value.toDouble();
      return parsed > 1 ? parsed / 100.0 : parsed;
    }
    if (value is String) {
      final trimmed = value.replaceAll('%', '').trim();
      final parsed = double.tryParse(trimmed);
      if (parsed == null) return null;
      return parsed > 1 ? parsed / 100.0 : parsed;
    }
    return null;
  }
}

/// Legacy Gemini API Service - Kept for reference (commented out for backup)
// class GeminiAiExtractionService {
//   late final GenerativeModel _model;
//   GeminiAiExtractionService() {
//     try {
//       _model = GenerativeModel(
//         model: 'gemini-1.5-flash-latest',
//         apiKey: EnvConfig.geminiApiKey,
//         generationConfig: GenerationConfig(
//           responseMimeType: 'application/json',
//         ),
//         systemInstruction: Content.system(
//           "You are a specialized financial extractor for Bukavu, DRC. Context: April 11, 2026. Extract JSON from raw text: item_name, total_amount, currency (USD/CDF), advance_paid, balance_due, due_date. If 'mille' or 'cinq cent' is used without currency, default to 'CDF'. Output ONLY valid JSON.",
//         ),
//       );
//     } catch (e, st) {
//       final message =
//           'AiExtractionService initialization failed: $e. Please verify that the model name is valid and that the API key has access to Gemini 1.5.';
//       print(message);
//       print(st);
//       rethrow;
//     }
//   }
//   Future<StructuredDataDTO> extractTransactionData(String rawContext) async {
//     try {
//       final response = await _model.generateContent([Content.text(rawContext)]);
//       final resultText = response.text;
//       if (resultText == null || resultText.isEmpty) {
//         throw AiParsingException('Failed to generate content from AI');
//       }
//       // Isolate JSON block to prevent conversational filler crashes
//       final regex = RegExp(r'\{[\s\S]*\}');
//       final match = regex.firstMatch(resultText);
//       if (match == null) {
//         throw AiParsingException('No valid JSON found in AI response.');
//       }
//       final jsonString = match.group(0)!;
//       final Map<String, dynamic> jsonMap = jsonDecode(jsonString);
//       return StructuredDataDTO.fromJson(jsonMap);
//     } catch (e) {
//       throw AiParsingException('Extraction failed: $e');
//     }
//   }
// }

/// Local LLM Service - Uses a local model hosted via Ollama or Python server
class LocalAiService {
  /// Default endpoint for Ollama on local PC: http://192.168.1.x:11434/api/generate
  /// For Android Emulator: http://10.0.2.2:11434/api/generate
  /// For iOS Simulator: http://localhost:11434/api/generate
  final String localEndpoint;
  final String modelName;
  final Duration requestTimeout;

  LocalAiService({
    this.localEndpoint =
        'http://127.0.0.1:11434/api/generate', // Emulator default
    this.modelName = 'qwen2.5-coder:3b',
    this.requestTimeout = const Duration(minutes: 3),
  });

  /// Strips inline comments starting with // from JSON string
  /// Handles: "due_date": "2025-01-01", // this is a comment
  /// Preserves // inside quoted strings
  static String _cleanJsonComments(String jsonString) {
    final lines = jsonString.split('\n');
    final cleanedLines = lines
        .map((line) {
          final commentIndex = line.indexOf('//');
          if (commentIndex < 0) return line;

          // Count quotes before the comment to determine if we're inside a string
          final beforeComment = line.substring(0, commentIndex);
          final quoteCount = beforeComment.split('"').length - 1;

          // Odd number of quotes = inside string, keep the line
          if (quoteCount % 2 == 1) return line;

          // Even number = outside string, remove comment and trailing whitespace
          return beforeComment.replaceAll(RegExp(r'\s+$'), '');
        })
        .join('\n');

    return cleanedLines;
  }

  /// Extracts and cleans JSON from LLM responses
  /// Handles multiple wrapping formats:
  /// - Qwen: json ... json (most common for qwen2.5-coder:3b)
  /// - Markdown: ```json ... ``` or ``` ... ```
  /// - Tilde: ~~~ ... ~~~
  static String _cleanMarkdownJson(String rawResponse) {
    String cleaned = rawResponse.trim();

    // Remove json...json wrapper (Qwen's default format)
    cleaned = cleaned.replaceAll(RegExp(r'^json\s*'), '');
    cleaned = cleaned.replaceAll(RegExp(r'\s*json$'), '');

    // Remove ```json...``` block (markdown fence)
    cleaned = cleaned.replaceAll(RegExp(r'^```(json)?\s*'), '');
    cleaned = cleaned.replaceAll(RegExp(r'\s*```$'), '');

    // Remove ~~~...~~~ block (alternative markdown fence)
    cleaned = cleaned.replaceAll(RegExp(r'^~~~\s*'), '');
    cleaned = cleaned.replaceAll(RegExp(r'\s*~~~$'), '');

    return cleaned.trim();
  }

  // ════════════════════════════════════════════════════════════════════════
  // OPTIMIZED PROMPT FOR QWEN2.5-CODER:3B
  // Concise, direct, action-oriented for fastest response
  // ════════════════════════════════════════════════════════════════════════
  static const String _systemPrompt = """
Role: Expert Financial Parser for DRC Business.
Task: Convert raw text into a strict JSON object.

Rules:
1. Output MUST be valid JSON only.
2. NO markdown code blocks (no ```json).
3. NO conversational text.
4. Currency normalization: "fc", "franc", "cdf" -> "CDF"; "dollar", "usd", "\$" -> "USD".
5. Numerical logic: If 'total_amount' and 'advance_paid' are found, 'balance_due' MUST be (total_amount - advance_paid).

Local Context (Bukavu):
- "mali" = goods/item
- "mille" = 1000
- "likuta" = money/payment

Schema:
{
  "item_name": string,
  "total_amount": number,
  "currency": "USD" | "CDF" | "EUR",
  "advance_paid": number,
  "balance_due": number,
  "quantity": number | null,
  "unit": string | null,
  "due_date": "YYYY-MM-DD" | null,
  "interest_rate": number | null,
  "principal_amount": number | null
}
""";
  Future<StructuredDataDTO> extractTransactionData(String rawContext) async {
    try {
      print(
        'DEBUG: [QWEN] Calling local LLM at $localEndpoint with model $modelName',
      );

      final requestBody = {
        'model': modelName,
        'prompt':
            '$_systemPrompt\n\nExtract financial data from this text: $rawContext',
        'stream': false,
      };

      print('DEBUG: [QWEN] Sending request to $localEndpoint');

      http.Response response;
      try {
        response = await http
            .post(
              Uri.parse(localEndpoint),
              headers: {'Content-Type': 'application/json'},
              body: jsonEncode(requestBody),
            )
            .timeout(requestTimeout);
      } catch (e) {
        if (e.toString().contains('timed out')) {
          throw AiParsingException(
            'Timeout: Local LLM server at $localEndpoint did not respond within ${requestTimeout.inSeconds}s.',
          );
        }
        rethrow;
      }

      print('DEBUG: [QWEN] Response status: ${response.statusCode}');

      if (response.statusCode != 200) {
        throw AiParsingException(
          'Local LLM server returned status ${response.statusCode}: ${response.body}',
        );
      }

      final jsonResponse = jsonDecode(response.body);
      if (jsonResponse is Map && jsonResponse.containsKey('error')) {
        throw AiParsingException('Ollama Error: ${jsonResponse['error']}');
      }
      var responseText = jsonResponse['response'] as String?;

      if (responseText == null || responseText.isEmpty) {
        throw AiParsingException('Empty response from local LLM');
      }

      print('DEBUG: [QWEN] Raw LLM response: $responseText');

      // Clean wrapper formats (Qwen, markdown, etc.)
      responseText = _cleanMarkdownJson(responseText);
      print('DEBUG: [QWEN] Cleaned response: $responseText');

      // Robustly extract JSON object: find first { and last }
      // This handles cases where Qwen adds extra text
      final openBrace = responseText.indexOf('{');
      final closeBrace = responseText.lastIndexOf('}');

      if (openBrace < 0 || closeBrace < 0 || openBrace >= closeBrace) {
        throw AiParsingException(
          'No valid JSON found in LLM response. Raw: $responseText',
        );
      }

      final jsonString = responseText.substring(openBrace, closeBrace + 1);
      print('DEBUG: [QWEN] Extracted JSON string: $jsonString');

      // Clean inline comments before decoding
      final cleanedJson = _cleanJsonComments(jsonString);
      print('DEBUG: [QWEN] After comment cleanup: $cleanedJson');

      final Map<String, dynamic> jsonMap = jsonDecode(cleanedJson);

      return StructuredDataDTO.fromJson(jsonMap);
    } on SocketException catch (e) {
      throw AiParsingException(
        'Connection Refused: Unable to reach local LLM server at $localEndpoint. '
        'Please ensure Ollama or your Python server is running. Error: $e',
      );
    } on FormatException catch (e) {
      print('DEBUG: [QWEN] JSON FormatException: $e');
      throw AiParsingException(
        'Invalid JSON format from LLM. The response may contain syntax errors or comments. '
        'Error: $e',
      );
    } catch (e) {
      print('DEBUG: [QWEN] Extraction Error Details: $e');
      throw AiParsingException('Extraction failed: $e');
    }
  }
}

/// Main AI Extraction Service
/// Currently configured to use LOCAL LLM (Ollama/Python server)
/// To switch back to Gemini, uncomment the GeminiAiExtractionService above and replace the implementation below
class AiExtractionService {
  late final LocalAiService _localService;

  /// Constructor for local LLM
  /// [localEndpoint]: URL to your local LLM server
  ///   - For Android Emulator: http://10.0.2.2:11434/api/generate (default)
  ///   - For physical device: Replace with your PC's IP (e.g., http://192.168.1.100:11434/api/generate)
  ///   - For iOS Simulator: http://localhost:11434/api/generate
  /// [modelName]: Name of the model running on your server (default: 'gemma')
  AiExtractionService({
    String localEndpoint = 'http://127.0.0.1:11434/api/generate',
    String modelName = 'qwen2.5-coder:3b',
    final Duration requestTimeout = const Duration(minutes: 3),
  }) {
    _localService = LocalAiService(
      localEndpoint: localEndpoint,
      modelName: modelName,
      requestTimeout: requestTimeout,
    );
    print(
      'DEBUG: [QWEN] AiExtractionService initialized with model: $modelName at $localEndpoint',
    );
  }

  Future<StructuredDataDTO> extractTransactionData(String rawContext) async {
    return _localService.extractTransactionData(rawContext);
  }

  // GEMINI BACKUP: To revert to Google Gemini, replace the above with:
  // late final Future<GenerativeModel> _modelFuture = _initializeModel();
  //
  // AiExtractionService();
  //
  // Future<GenerativeModel> _initializeModel() async {
  //   try {
  //     print('DEBUG: Initializing Gemini 2.5 model...');
  //     final model = GenerativeModel(
  //       model: 'gemini-2.5-flash',
  //       apiKey: EnvConfig.geminiApiKey,
  //       generationConfig: GenerationConfig(
  //         responseMimeType: 'application/json',
  //         temperature: 0.0,
  //       ),
  //       systemInstruction: Content.system(
  //         "You are a strict JSON financial extractor for Keba in Bukavu, DRC. "
  //         "Context: April 13, 2026. Use local Bukavu financial terms like 'mali', 'mille', 'fc', 'verre', 'fin du mois', and 'cahier'. "
  //         "If a quantity and unit are present, include 'quantity' and 'unit'. "
  //         "If no currency is explicit, normalize to USD or CDF. "
  //         "If no advance payment is present, set advance_paid to 0.0. "
  //         "Return only a valid JSON object with these exact keys:\n"
  //         "{\n"
  //         "  \"item_name\": \"string\",\n"
  //         "  \"amount\": number,\n"
  //         "  \"currency\": \"USD\" | \"CDF\",\n"
  //         "  \"quantity\": number | null,\n"
  //         "  \"unit\": \"string\" | null,\n"
  //         "  \"advance_paid\": number,\n"
  //         "  \"balance_due\": number,\n"
  //         "  \"due_date\": string | null\n"
  //         "}\n"
  //         "CRITICAL: Output only raw JSON without markdown fences or any extra commentary.",
  //       ),
  //     );
  //     print('DEBUG: Gemini model initialized');
  //     return model;
  //   } catch (e, st) {
  //     print('DEBUG: Gemini initialization failed: $e');
  //     print(st);
  //     rethrow;
  //   }
  // }
  //
  // Future<StructuredDataDTO> extractTransactionData(String rawContext) async {
  //   try {
  //     final model = await _modelFuture;
  //     print('DEBUG: Calling Gemini model...');
  //     final response = await model
  //         .generateContent([Content.text(rawContext)])
  //         .timeout(
  //           const Duration(seconds: 15),
  //           onTimeout: () =>
  //               throw Exception("Connexion trop lente, réessayez."),
  //         );
  //     final resultText = response.text;
  //
  //     if (resultText == null || resultText.isEmpty) {
  //       throw AiParsingException('Empty AI response');
  //     }
  //
  //     final regex = RegExp(r'\{[\s\S]*\}');
  //     final match = regex.firstMatch(resultText);
  //
  //     if (match == null) {
  //       throw AiParsingException('No valid JSON found in: $resultText');
  //     }
  //
  //     return StructuredDataDTO.fromJson(jsonDecode(match.group(0)!));
  //   } catch (e) {
  //     print('DEBUG: Extraction Error Details: $e');
  //     throw AiParsingException('Extraction failed: $e');
  //   }
  // }
}
