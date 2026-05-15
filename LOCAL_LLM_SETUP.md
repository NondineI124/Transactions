# Local LLM Setup Guide for AiExtractionService

## Overview
The `AiExtractionService` has been refactored to support local Ollama/Python servers instead of Google Gemini API. The Gemini code is preserved in comments for easy backup/revert.

## Setting Up Ollama (Recommended)

### 1. Install Ollama
- Download from: https://ollama.ai
- Install for your operating system (Windows, Mac, Linux)

### 2. Pull Gemma Model
```bash
ollama pull gemma
```

### 3. Run Ollama Server
```bash
ollama serve
```
This starts the server on `http://localhost:11434` by default.

## Configuring Your Flutter App

### For Android Emulator
The default endpoint is already configured for emulator:
```dart
AiExtractionService()
// Uses: http://10.0.2.2:11434/api/generate
// Note: 10.0.2.2 is the special IP for accessing your PC from Android emulator
```

### For Physical Android Device
Replace the endpoint with your PC's local network IP:
```dart
AiExtractionService(
  localEndpoint: 'http://192.168.1.100:11434/api/generate'
  // Replace 192.168.1.100 with your PC's actual IP address
)
```

To find your PC's IP:
- **Windows**: Open Command Prompt and run `ipconfig` (look for "IPv4 Address")
- **Mac/Linux**: Run `ifconfig` or `hostname -I`

### For iOS Simulator
```dart
AiExtractionService(
  localEndpoint: 'http://localhost:11434/api/generate'
)
```

### For iOS Physical Device
```dart
AiExtractionService(
  localEndpoint: 'http://192.168.1.100:11434/api/generate'
  // Replace 192.168.1.100 with your PC's IP
)
```

## Using a Custom Model

To use a different model (e.g., `mistral`, `neural-chat`):
```dart
AiExtractionService(
  localEndpoint: 'http://10.0.2.2:11434/api/generate',
  modelName: 'mistral'
)
```

First pull the model in Ollama:
```bash
ollama pull mistral
```

## Using a Python Server (Alternative)

If you prefer to host the model with Python (e.g., using `llama-cpp-python`):

### 1. Install and Run Python LLM Server
```bash
pip install llama-cpp-python
python -m llama_cpp.server --model ./path/to/gemma.gguf --host 0.0.0.0 --port 8000
```

### 2. Configure in Flutter
```dart
AiExtractionService(
  localEndpoint: 'http://10.0.2.2:8000/v1/completions',
  // Adjust endpoint based on your server's API
  modelName: 'gemma'
)
```

## Troubleshooting

### "Connection Refused" Error
- **Problem**: `Connection Refused: Unable to reach local LLM server at http://10.0.2.2:11434/api/generate`
- **Solutions**:
  1. Ensure Ollama is running: `ollama serve`
  2. Check firewall isn't blocking port 11434
  3. Verify server endpoint is correct
  4. For emulator: Use `10.0.2.2`, not `localhost`

### Timeout Errors
- **Problem**: `Timeout: Local LLM server did not respond within 30s`
- **Solutions**:
  1. Increase timeout in code: 
     ```dart
     AiExtractionService(localEndpoint: '...', requestTimeout: Duration(seconds: 60))
     ```
  2. Check server resource usage (CPU, RAM)
  3. Try a smaller model or reduce input length

### Empty Response / JSON Parse Error
- **Problem**: Server returns empty or malformed JSON
- **Solutions**:
  1. Check Ollama model is properly loaded: `ollama show gemma`
  2. Test server manually with curl:
     ```bash
     curl -X POST http://localhost:11434/api/generate \
       -H "Content-Type: application/json" \
       -d '{"model": "gemma", "prompt": "Hello", "stream": false}'
     ```
  3. Ensure model supports the prompt format

## Testing the Setup

### 1. Test Ollama Server Health
```bash
curl http://localhost:11434/api/tags
```

### 2. Test Extraction Service Directly
```dart
final service = AiExtractionService(
  localEndpoint: 'http://10.0.2.2:11434/api/generate'
);

try {
  final result = await service.extractTransactionData(
    'I bought 5 bananas for 1000 CDF'
  );
  print('Extracted: ${result.itemName}, ${result.totalAmount} ${result.currency}');
} catch (e) {
  print('Error: $e');
}
```

## Reverting to Google Gemini

If you need to switch back to Google Gemini:

1. In [ai_extraction_service.dart](lib/data/services/ai_extraction_service.dart):
   - Find the `// GEMINI BACKUP:` section
   - Replace the `LocalAiService` implementation with the commented Gemini code
   - Uncomment the imports: `package:google_generative_ai` and `env_config.dart`

2. The old Gemini code is preserved as comments for reference.

## Performance Notes

- **Gemma (3B)**: Fast on most devices, good for basic extraction
- **Mistral (7B)**: Slower but more accurate, requires more resources
- **Response Time**: Typically 5-15 seconds depending on model, device, and input length
- **Memory**: Local models run on your device, no internet required after model download

## Debugging

The service logs detailed debug messages:
```
DEBUG: Calling local LLM at http://10.0.2.2:11434/api/generate with model gemma
DEBUG: Sending request to http://10.0.2.2:11434/api/generate
DEBUG: Response status: 200
DEBUG: Raw LLM response: {...}
```

Check the Flutter console (logcat/Xcode) for these messages to troubleshoot issues.

## Required Dependencies

Already included in `pubspec.yaml`:
- `http: ^1.6.0` - For REST requests
- `google_generative_ai: ^0.4.7` - For backup Gemini support

No additional packages required for local LLM!
