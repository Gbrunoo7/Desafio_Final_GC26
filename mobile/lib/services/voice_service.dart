import 'package:speech_to_text/speech_to_text.dart';

class VoiceService {
  final SpeechToText _speech = SpeechToText();
  bool _initialized = false;
  String? _localeId;

  bool get isListening => _speech.isListening;
  bool get isAvailable => _initialized;

  Future<bool> initialize({
    void Function(String status)? onStatus,
    void Function(String error)? onError,
  }) async {
    if (_initialized) return true;
    try {
      _initialized = await _speech.initialize(
        onStatus: onStatus,
        onError: (err) => onError?.call(err.errorMsg),
      );
      if (_initialized) {
        final locales = await _speech.locales();
        for (final locale in locales) {
          final id = locale.localeId.toLowerCase();
          if (id == 'pt_br' || id == 'pt-br') {
            _localeId = locale.localeId;
            break;
          }
        }
        _localeId ??= 'pt_BR';
      }
    } catch (error) {
      _initialized = false;
      onError?.call(error.toString());
    }
    return _initialized;
  }

  Future<bool> startListening({
    required void Function(String recognizedWords, bool isFinal) onResult,
    void Function(String status)? onStatus,
    void Function(String error)? onError,
  }) async {
    final ok = await initialize(onStatus: onStatus, onError: onError);
    if (!ok) return false;

    await _speech.listen(
      listenOptions: SpeechListenOptions(
        localeId: _localeId,
        listenFor: const Duration(seconds: 30),
        pauseFor: const Duration(seconds: 4),
        partialResults: true,
        cancelOnError: true,
      ),
      onResult: (result) {
        onResult(result.recognizedWords, result.finalResult);
      },
    );
    return true;
  }

  Future<void> stopListening() async {
    if (_speech.isListening) {
      await _speech.stop();
    }
  }
}
