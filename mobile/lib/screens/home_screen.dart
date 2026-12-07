import '../widgets/tactile_button.dart';
import 'dart:async';

import 'package:flutter/material.dart';

import '../config.dart';
import '../models/itinerary.dart';
import '../models/place.dart';
import '../services/api_service.dart';
import '../services/feedback_service.dart';
import '../services/location_service.dart';
import '../services/mock_api_service.dart';
import '../services/voice_service.dart';
import '../theme/app_theme.dart';
import '../widgets/pulsing_mic_button.dart';
import '../widgets/editorial_widgets.dart';
import '../widgets/top_notification.dart';
import '../widgets/user_menu_overlay.dart';
import 'history_screen.dart';
import 'itinerary_screen.dart';
import 'manual_location_screen.dart';

enum _HomeScreenStateMode { voice, typing, configure }

enum _LocationSource { gps, manual }

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    this.apiServiceOverride,
    this.feedbackService,
    this.locationService,
    this.voiceService,
  });

  final ItineraryApiService? apiServiceOverride;
  final FeedbackService? feedbackService;
  final LocationService? locationService;
  final VoiceService? voiceService;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int get _totalConfigPages => _surpriseMeMode ? 6 : 5;

  static const List<
      ({String label, String prompt, String caption, Color color})>
      _moodOptions = [
    (
      label: 'Café & cultura',
      prompt: 'Arte e café tranquilo',
      caption: 'Uma pausa para o café. Outra para descobrir arte.',
      color: AppTheme.coral,
    ),
    (
      label: 'Ao ar livre',
      prompt: 'Parque e gastronomia',
      caption: 'Parques, caminhos e uma boa parada para comer.',
      color: AppTheme.sky,
    ),
    (
      label: 'Sem gastar',
      prompt: 'Passeio gratuito e cultura',
      caption: 'Lugares e programas para aproveitar sem ingresso.',
      color: AppTheme.rose,
    ),
  ];

  static const List<({double value, String label, String subtitle})>
      _budgetOptions = [
    (value: 0, label: 'Somente gratuito', subtitle: 'Sem gastos com entrada'),
    (value: 50, label: 'Até R\$ 50', subtitle: 'Passeio econômico'),
    (value: 100, label: 'Até R\$ 100', subtitle: 'Equilibrado com café/almoço'),
    (value: 200, label: 'Até R\$ 200', subtitle: 'Mais liberdade nas escolhas'),
    (value: 500, label: 'Orçamento livre', subtitle: 'Sem limite apertado'),
  ];

  static const List<String> _quickPrompts = [
    'Arte e café tranquilo',
    'Passeio gratuito e cultura',
    'Parque e gastronomia',
    'Museus no centro histórico',
  ];

  late final FeedbackService _feedbackService;
  late final LocationService _locationService;
  late final VoiceService _voiceService;
  final TextEditingController _textController = TextEditingController();
  final FocusNode _typingFocusNode = FocusNode();
  final PageController _configPageController = PageController();

  _HomeScreenStateMode _mode = _HomeScreenStateMode.voice;
  _HomeScreenStateMode _previousBeforeConfigure = _HomeScreenStateMode.voice;
  int _configPage = 0;
  bool _surpriseMeMode = false;
  String? _selectedSurpriseMoodPrompt;

  double _budget = 100.0;
  bool _accessible = false;
  int _maxStops = 4;
  DateTime _selectedDate = DateTime.now();
  TransportMode? _transport = TransportMode.aPe;

  _LocationSource _locationSource = _LocationSource.gps;
  LocationResult? _gpsResult;
  ManualPointResult? _manualPoint;
  bool _loadingLocation = false;

  bool _isListening = false;
  double _soundLevel = 0.0;
  String? _voiceStatus;
  Timer? _silenceAdvanceTimer;
  String _lastHeardWords = '';
  bool _voiceAdvanceTriggered = false;
  bool _submitting = false;

  String _apiBaseUrl = AppConfig.defaultApiBaseUrl;
  bool _useMock = AppConfig.defaultUseMock;
  int _rejectedCount = 0;
  int _likedCount = 0;
  List<SavedItinerary> _history = const [];

  SavedItinerary? get _lastSavedItinerary =>
      _history.isEmpty ? null : _history.first;

  bool get _hasActiveItinerary =>
      _lastSavedItinerary != null && !_lastSavedItinerary!.isCompleted;

  bool get _isMockActive =>
      _useMock || widget.apiServiceOverride is MockItineraryApiService;

  Future<bool> _confirmIfActiveItinerary() async {
    if (!_hasActiveItinerary) return true;
    return showReplaceActiveItineraryOverlay(context);
  }

  @override
  void initState() {
    super.initState();
    _feedbackService = widget.feedbackService ?? FeedbackService();
    _locationService = widget.locationService ?? LocationService();
    _voiceService = widget.voiceService ?? VoiceService();
    _initStateData();
  }

  @override
  void dispose() {
    _silenceAdvanceTimer?.cancel();
    _voiceService.stopListening();
    _textController.dispose();
    _typingFocusNode.dispose();
    _configPageController.dispose();
    super.dispose();
  }

  Future<void> _initStateData() async {
    final url = await _feedbackService.getApiBaseUrl();
    final useMock = await _feedbackService.getUseMock();
    final feedback = await _feedbackService.loadFeedback();
    final history = await _feedbackService.loadItineraryHistory();
    if (!mounted) return;
    setState(() {
      _apiBaseUrl = url;
      _useMock = useMock;
      _likedCount = feedback.liked.length;
      _rejectedCount = feedback.rejected.length;
      _history = history;
    });
    await _refreshLocation();
  }

  ItineraryApiService _resolveApiService() {
    if (widget.apiServiceOverride != null) return widget.apiServiceOverride!;
    if (_useMock) return MockItineraryApiService();
    return HttpItineraryApiService(baseUrl: _apiBaseUrl);
  }

  Future<void> _refreshLocation() async {
    setState(() => _loadingLocation = true);
    final result = await _locationService.getCurrentLocation();
    if (!mounted) return;
    setState(() {
      _gpsResult = result;
      _loadingLocation = false;
    });
  }

  Future<void> _pickManualLocation() async {
    final basePoint = _manualPoint?.point ??
        _gpsResult?.point ??
        LocationService.defaultPortoAlegre;

    final result = await Navigator.of(context).push<ManualPointResult>(
      MaterialPageRoute<ManualPointResult>(
        builder: (_) => ManualLocationScreen(initialPoint: basePoint),
      ),
    );
    if (result != null && mounted) {
      setState(() {
        _manualPoint = result;
        _locationSource = _LocationSource.manual;
      });
    }
  }

  void _scheduleAutoFinishVoice() {
    _silenceAdvanceTimer?.cancel();
    _silenceAdvanceTimer = Timer(const Duration(milliseconds: 2200), () {
      if (!mounted || !_isListening || _voiceAdvanceTriggered) return;
      final spoken = _textController.text.trim();
      if (spoken.isNotEmpty) {
        _finishVoiceAndAdvance(spoken);
      }
    });
  }

  Future<void> _finishVoiceAndAdvance(String spokenText) async {
    if (_voiceAdvanceTriggered) return;
    final cleaned = spokenText.trim();
    if (cleaned.isEmpty) return;

    _voiceAdvanceTriggered = true;
    _silenceAdvanceTimer?.cancel();
    await _voiceService.stopListening();
    if (!mounted) return;

    _textController.text = cleaned;
    _enterConfigureFrom(_HomeScreenStateMode.voice, surprise: false);
  }

  Future<void> _toggleVoice() async {
    if (_isListening) {
      _silenceAdvanceTimer?.cancel();
      await _voiceService.stopListening();
      if (!mounted) return;
      final full = _textController.text.trim();
      if (full.isNotEmpty) {
        _voiceAdvanceTriggered = true;
        _enterConfigureFrom(_HomeScreenStateMode.voice, surprise: false);
      } else {
        setState(() {
          _isListening = false;
          _soundLevel = 0.0;
          _voiceStatus = 'Nenhuma fala captada. Tente novamente ou digite.';
        });
      }
      return;
    }

    _silenceAdvanceTimer?.cancel();
    _voiceAdvanceTriggered = false;
    _lastHeardWords = '';
    _textController.clear();
    setState(() {
      _voiceStatus = 'Preparando microfone...';
      _surpriseMeMode = false;
    });

    final started = await _voiceService.startListening(
      onSoundLevel: (level) {
        if (!mounted || !_isListening) return;
        setState(() => _soundLevel = level);
      },
      onResult: (words, isFinal) {
        if (!mounted || _voiceAdvanceTriggered) return;
        final cleaned = words.trim();
        if (cleaned.isNotEmpty) {
          final changed = cleaned != _lastHeardWords;
          _lastHeardWords = cleaned;
          _textController.value = TextEditingValue(
            text: cleaned,
            selection: TextSelection.collapsed(offset: cleaned.length),
          );
          if (changed) {
            _scheduleAutoFinishVoice();
            setState(() {});
          }
        }
        if (isFinal && cleaned.isNotEmpty) {
          _finishVoiceAndAdvance(cleaned);
        }
      },
      onStatus: (status) {
        if (!mounted || _voiceAdvanceTriggered) return;
        if (status == 'done' || status == 'notListening') {
          _silenceAdvanceTimer?.cancel();
          final current = _textController.text.trim();
          if (current.isNotEmpty && _mode == _HomeScreenStateMode.voice) {
            _finishVoiceAndAdvance(current);
          } else {
            setState(() {
              _isListening = false;
              _soundLevel = 0.0;
            });
          }
        }
      },
      onError: (err) {
        if (!mounted || _voiceAdvanceTriggered) return;
        _silenceAdvanceTimer?.cancel();
        final current = _textController.text.trim();
        if (current.isNotEmpty && _mode == _HomeScreenStateMode.voice) {
          _finishVoiceAndAdvance(current);
          return;
        }
        setState(() {
          _isListening = false;
          _soundLevel = 0.0;
          _voiceStatus =
              'Microfone indisponível ($err). Use "Prefiro digitar".';
        });
      },
    );

    if (!mounted) return;
    if (started) {
      setState(() {
        _isListening = true;
        _voiceStatus = 'Pode falar agora — estou ouvindo...';
      });
    } else {
      setState(() {
        _isListening = false;
        _soundLevel = 0.0;
        _voiceStatus =
            'Voz indisponível neste aparelho. Use "Prefiro digitar".';
      });
    }
  }

  void _openTypingScreen() {
    _silenceAdvanceTimer?.cancel();
    if (_isListening) {
      _voiceService.stopListening();
    }
    setState(() {
      _isListening = false;
      _soundLevel = 0.0;
      _voiceStatus = null;
      _mode = _HomeScreenStateMode.typing;
    });
    Future<void>.delayed(const Duration(milliseconds: 220), () {
      if (mounted && _mode == _HomeScreenStateMode.typing) {
        _typingFocusNode.requestFocus();
      }
    });
  }

  void _startSurpriseMe() {
    _enterConfigureFrom(_HomeScreenStateMode.voice, surprise: true);
  }

  void _resetAndReturnHome() {
    _silenceAdvanceTimer?.cancel();
    _typingFocusNode.unfocus();
    if (_isListening) {
      _voiceService.stopListening();
    }
    setState(() {
      _isListening = false;
      _soundLevel = 0.0;
      _voiceStatus = null;
      _surpriseMeMode = false;
      _selectedSurpriseMoodPrompt = null;
      _lastHeardWords = '';
      _voiceAdvanceTriggered = false;
      _textController.clear();
      _configPage = 0;
      _mode = _HomeScreenStateMode.voice;
    });
  }

  Future<void> _confirmCancelToHome() async {
    _typingFocusNode.unfocus();
    final shouldExit = await showTopCancelWarningOverlay(context);
    if (shouldExit && mounted) {
      _resetAndReturnHome();
    }
  }

  void _enterConfigureFrom(
    _HomeScreenStateMode source, {
    required bool surprise,
  }) {
    _silenceAdvanceTimer?.cancel();
    _typingFocusNode.unfocus();
    if (_isListening) {
      _voiceService.stopListening();
    }
    setState(() {
      _isListening = false;
      _soundLevel = 0.0;
      _voiceStatus = null;
      _previousBeforeConfigure = source;
      _surpriseMeMode = surprise;
      _selectedSurpriseMoodPrompt = null;
      if (surprise) {
        _lastHeardWords = '';
        _textController.clear();
      }
      _configPage = 0;
      _mode = _HomeScreenStateMode.configure;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_configPageController.hasClients) {
        _configPageController.jumpToPage(0);
      }
    });
  }

  void _handleConfigBack() {
    if (_configPage > 0) {
      _configPageController.previousPage(
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      );
    } else {
      setState(() {
        _mode = _previousBeforeConfigure;
        _voiceStatus = null;
      });
    }
  }

  void _handleConfigNext() {
    if (_configPage < _totalConfigPages - 1) {
      _configPageController.nextPage(
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      );
    } else {
      _generateItinerary();
    }
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate:
          _selectedDate.isBefore(DateTime(now.year, now.month, now.day))
              ? DateTime(now.year, now.month, now.day)
              : _selectedDate,
      locale: const Locale('pt', 'BR'),
      helpText: 'Data do passeio',
      cancelText: 'Cancelar',
      confirmText: 'Escolher data',
      fieldLabelText: 'Data do passeio',
      fieldHintText: 'dd/mm/aaaa',
      errorFormatText: 'Use o formato dd/mm/aaaa.',
      errorInvalidText: 'Escolha uma data entre hoje e os próximos 90 dias.',
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 90)),
    );
    if (picked != null && mounted) {
      setState(() => _selectedDate = picked);
    }
  }

  String _formatIsoDate(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  String _formatFriendlyDate(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final chosen = DateTime(date.year, date.month, date.day);
    final diff = chosen.difference(today).inDays;
    if (diff == 0) return 'Hoje';
    if (diff == 1) return 'Amanhã';
    final d = date.day.toString().padLeft(2, '0');
    final m = date.month.toString().padLeft(2, '0');
    return '$d/$m/${date.year}';
  }

  String _budgetShortLabel() {
    if (_budget == 0) return 'Grátis';
    if (_budget >= 500) return 'Livre';
    return 'Até R\$ ${_budget.round()}';
  }

  bool get _canGenerate {
    if (_mode != _HomeScreenStateMode.configure) return false;
    return _surpriseMeMode || _textController.text.trim().isNotEmpty;
  }

  Future<void> _openSavedItinerary() async {
    final saved = _lastSavedItinerary;
    if (saved == null) return;
    final api = _resolveApiService();
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ItineraryScreen(
          initialItinerary: saved.itinerary,
          originalRequest: saved.request,
          userLocation: saved.userLocation,
          apiService: api,
          feedbackService: _feedbackService,
          locationService: _locationService,
          startingLabel: saved.startingLabel,
          savedId: saved.id,
          createdAt: saved.createdAt,
          initialVisitedIds: saved.visitedStopIds,
          isMockMode: _isMockActive,
        ),
      ),
    );
    await _reloadLocalState();
  }

  Future<void> _openHistoryScreen() async {
    final api = _resolveApiService();
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => HistoryScreen(
          apiService: api,
          feedbackService: _feedbackService,
          locationService: _locationService,
          isMockMode: _isMockActive,
        ),
      ),
    );
    await _reloadLocalState();
  }

  Future<void> _reloadLocalState() async {
    final feedback = await _feedbackService.loadFeedback();
    final history = await _feedbackService.loadItineraryHistory();
    if (!mounted) return;
    setState(() {
      _likedCount = feedback.liked.length;
      _rejectedCount = feedback.rejected.length;
      _history = history;
    });
  }

  Future<void> _generateItinerary() async {
    if (_submitting || !_canGenerate) return;

    if (!await _confirmIfActiveItinerary()) return;
    if (!mounted) return;

    setState(() => _submitting = true);

    try {
      final LocationPoint location;
      final String startingLabel;

      if (_locationSource == _LocationSource.manual && _manualPoint != null) {
        location = _manualPoint!.point;
        startingLabel = _manualPoint!.label;
      } else {
        final gps = _gpsResult ?? await _locationService.getCurrentLocation();
        location = gps.point;
        startingLabel = gps.isFromGps ? 'Meu GPS' : 'Centro de Porto Alegre';
      }

      final feedback = await _feedbackService.loadFeedback();
      final request = ItineraryRequest(
        location: location,
        date: _formatIsoDate(_selectedDate),
        preferences: const [],
        budget: _budget,
        accessible: _accessible,
        maxStops: _maxStops,
        text: _surpriseMeMode
            ? _selectedSurpriseMoodPrompt
            : _textController.text.trim(),
        feedbackRejeitados: feedback.rejected.toList(),
        feedbackAprovados: feedback.liked.toList(),
        transport: _transport,
      );

      final api = _resolveApiService();
      final response = await api.createItinerary(request);
      final now = DateTime.now();

      await _feedbackService.saveItinerary(
        SavedItinerary(
          id: response.itineraryId,
          createdAt: now,
          itinerary: response,
          request: request,
          userLocation: location,
          startingLabel: startingLabel,
        ),
      );

      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ItineraryScreen(
            initialItinerary: response,
            originalRequest: request,
            userLocation: location,
            apiService: api,
            feedbackService: _feedbackService,
            locationService: _locationService,
            startingLabel: startingLabel,
            savedId: response.itineraryId,
            createdAt: now,
            isMockMode: _isMockActive,
          ),
        ),
      );

      if (!mounted) return;
      _resetAndReturnHome();
      await _reloadLocalState();
    } on ApiException catch (error) {
      if (!mounted) return;
      _showErrorDialog(error.message);
    } catch (_) {
      if (!mounted) return;
      _showErrorDialog('Erro inesperado ao gerar seu itinerário.');
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  void _showErrorDialog(String message) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Não foi possível gerar o roteiro'),
        content: Text(message),
        actions: [
          if (!_useMock && widget.apiServiceOverride == null)
            TextButton(
              onPressed: () async {
                Navigator.of(ctx).pop();
                await _feedbackService.setUseMock(true);
                if (!mounted) return;
                setState(() => _useMock = true);
                showTopNotification(
                  context,
                  'Modo simulado ativado! Toque em "Gerar itinerário" novamente.',
                );
              },
              child: const Text('Usar modo simulado'),
            ),
          TactileButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Entendi'),
          ),
        ],
      ),
    );
  }

  Future<void> _openSettings() async {
    final urlController = TextEditingController(text: _apiBaseUrl);
    var tempUseMock = _useMock;
    String? healthMessage;
    bool checkingHealth = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: AppTheme.paper,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                4,
                20,
                MediaQuery.of(ctx).viewInsets.bottom + 24,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Conexão e Preferências',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.ink,
                    ),
                  ),
                  const SizedBox(height: 12),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Modo simulado (offline / mock)'),
                    subtitle: const Text(
                      'Usa dados locais de Porto Alegre sem precisar do servidor.',
                    ),
                    value: tempUseMock,
                    onChanged: (value) =>
                        setModalState(() => tempUseMock = value),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: urlController,
                    enabled: !tempUseMock,
                    decoration: const InputDecoration(
                      labelText: 'URL do Backend FastAPI',
                      hintText: 'http://127.0.0.1:8000',
                      helperText:
                          'USB: use 127.0.0.1:8000 com adb reverse tcp:8000 tcp:8000',
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      TactileOutlinedButton.icon(
                        onPressed: tempUseMock || checkingHealth
                            ? null
                            : () async {
                                setModalState(() {
                                  checkingHealth = true;
                                  healthMessage = null;
                                });
                                final ok = await HttpItineraryApiService(
                                  baseUrl: urlController.text.trim(),
                                ).checkHealth();
                                setModalState(() {
                                  checkingHealth = false;
                                  healthMessage = ok
                                      ? 'Backend respondeu OK (/health)!'
                                      : 'Sem resposta em ${urlController.text.trim()}';
                                });
                              },
                        icon: checkingHealth
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.wifi_tethering, size: 18),
                        label: const Text('Testar'),
                      ),
                      const Spacer(),
                      TactileButton(
                        onPressed: () async {
                          final nextUrl = urlController.text.trim().isEmpty
                              ? AppConfig.defaultApiBaseUrl
                              : urlController.text.trim();
                          await _feedbackService.setApiBaseUrl(nextUrl);
                          await _feedbackService.setUseMock(tempUseMock);
                          if (!mounted) return;
                          setState(() {
                            _apiBaseUrl = nextUrl;
                            _useMock = tempUseMock;
                          });
                          if (ctx.mounted) Navigator.of(ctx).pop();
                        },
                        child: const Text('Salvar'),
                      ),
                    ],
                  ),
                  if (healthMessage != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      healthMessage!,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.primary,
                      ),
                    ),
                  ],
                  const Divider(height: 24),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Salvo no aparelho: $_likedCount gostei • $_rejectedCount não gostei',
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: AppTheme.mutedInk,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: (_likedCount + _rejectedCount) == 0
                            ? null
                            : () async {
                                await _feedbackService.clearFeedback();
                                if (!mounted) return;
                                setState(() {
                                  _likedCount = 0;
                                  _rejectedCount = 0;
                                });
                                if (ctx.mounted) Navigator.of(ctx).pop();
                              },
                        child: const Text('Limpar'),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
    urlController.dispose();
  }

  PreferredSizeWidget _buildAppBar() {
    if (_mode == _HomeScreenStateMode.voice) {
      return AppBar(
        title: const Text('itinerários'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: ActionChip(
              avatar: Icon(
                _useMock ? Icons.science_outlined : Icons.cloud_done_outlined,
                size: 15,
                color: AppTheme.primary,
              ),
              label: Text(
                _useMock ? 'Demonstração' : 'Modo online',
                style: const TextStyle(fontSize: 12),
              ),
              visualDensity: VisualDensity.compact,
              onPressed: _openSettings,
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: IconButton(
              tooltip: 'Menu do usuário',
              onPressed: () => showUserMenuOverlay(
                context,
                likedCount: _likedCount,
                rejectedCount: _rejectedCount,
                historyCount: _history.length,
                onOpenHistory: _openHistoryScreen,
              ),
              icon: CircleAvatar(
                radius: 17,
                backgroundColor: AppTheme.primary.withValues(alpha: 0.12),
                child: const Icon(
                  Icons.person_outline_rounded,
                  size: 20,
                  color: AppTheme.primary,
                ),
              ),
            ),
          ),
        ],
      );
    }

    return AppBar(
      automaticallyImplyLeading: false,
      leading: IconButton(
        tooltip: 'Encerrar e voltar para a home',
        onPressed: _confirmCancelToHome,
        icon: const Icon(Icons.close_rounded, size: 26),
      ),
      actions: [
        if (_mode == _HomeScreenStateMode.configure)
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: Text(
                '${_configPage + 1} / $_totalConfigPages',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.mutedInk,
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget? _buildBottomBar() {
    if (_mode == _HomeScreenStateMode.typing) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
          child: ValueListenableBuilder<TextEditingValue>(
            valueListenable: _textController,
            builder: (context, value, _) {
              final hasText = value.text.trim().isNotEmpty;
              return SizedBox(
                width: double.infinity,
                child: TactileButton(
                  onPressed: hasText
                      ? () => _enterConfigureFrom(
                            _HomeScreenStateMode.typing,
                            surprise: false,
                          )
                      : null,
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                  child: const Text(
                    'Continuar',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                ),
              );
            },
          ),
        ),
      );
    }

    if (_mode == _HomeScreenStateMode.configure) {
      final isLast = _configPage == _totalConfigPages - 1;
      return SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
          decoration: const BoxDecoration(
            color: AppTheme.background,
            border: Border(top: BorderSide(color: AppTheme.cardBorder)),
          ),
          child: Row(
            children: [
              TactileOutlinedButton.icon(
                onPressed: _submitting ? null : _handleConfigBack,
                style: OutlinedButton.styleFrom(
                  backgroundColor: AppTheme.sky,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                ),
                icon: const Icon(Icons.arrow_back_rounded, size: 18),
                label: const Text(
                  'Voltar',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TactileButton(
                  onPressed: _submitting ? null : _handleConfigNext,
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 14,
                    ),
                  ),
                  child: _submitting
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: AppTheme.ink,
                          ),
                        )
                      : Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Flexible(
                                child: Text(
                              isLast ? 'Gerar itinerário' : 'Continuar',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontFamily: 'Atkinson',
                                fontSize: 15.5,
                                fontWeight: FontWeight.w600,
                              ),
                            )),
                            const SizedBox(width: 8),
                            Icon(
                              isLast
                                  ? Icons.route_outlined
                                  : Icons.arrow_forward_rounded,
                              size: 18,
                            ),
                          ],
                        ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return null;
  }

  @override
  Widget build(BuildContext context) {
    final bottomBar = _buildBottomBar();
    return Scaffold(
      resizeToAvoidBottomInset: true,
      appBar: _buildAppBar(),
      body: CityGrid(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 430),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              child: switch (_mode) {
                _HomeScreenStateMode.voice => _buildVoiceScreen(),
                _HomeScreenStateMode.typing => _buildTypingScreen(),
                _HomeScreenStateMode.configure => _buildConfigureWizard(),
              },
            ),
          ),
        ),
      ),
      bottomNavigationBar: bottomBar == null
          ? null
          : Align(
              alignment: Alignment.bottomCenter,
              heightFactor: 1,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 430),
                child: bottomBar,
              ),
            ),
    );
  }

  Widget _buildVoiceScreen() {
    final spokenText = _textController.text.trim();
    return LayoutBuilder(
      key: const ValueKey('screen_voice'),
      builder: (context, constraints) {
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 14, 24, 24),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight:
                  (constraints.maxHeight - 38).clamp(0.0, double.infinity),
            ),
            child: IntrinsicHeight(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: PosterHeadline(wide: false, fontSize: 52),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Center(
                    child: PulsingMicButton(
                      isListening: _isListening,
                      soundLevel: _soundLevel,
                      onPressed: _toggleVoice,
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Conte sua vontade. A gente monta o roteiro do seu jeito.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                      height: 1.4,
                      color: AppTheme.mutedInk,
                    ),
                  ),
                  if (spokenText.isNotEmpty && _isListening) ...[
                    const SizedBox(height: 8),
                    Text(
                      '“$spokenText”',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 16, height: 1.4),
                    ),
                  ],
                  if (_voiceStatus != null) ...[
                    const SizedBox(height: 6),
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        _voiceStatus!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 13.5,
                          height: 1.4,
                          color: AppTheme.mutedInk,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: TactileOutlinedButton.icon(
                          onPressed: _openTypingScreen,
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 12,
                            ),
                          ),
                          icon: const Icon(Icons.edit_outlined, size: 17),
                          label: const FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text('Prefiro digitar'),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TactileOutlinedButton.icon(
                          onPressed: _startSurpriseMe,
                          style: OutlinedButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: AppTheme.ink,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 12,
                            ),
                          ),
                          icon: const Icon(Icons.shuffle, size: 17),
                          label: const FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text('Me surpreenda'),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (_lastSavedItinerary != null) ...[
                    const SizedBox(height: 36),
                    const Spacer(),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        TextButton.icon(
                          onPressed: _openSavedItinerary,
                          style: TextButton.styleFrom(
                            foregroundColor: AppTheme.ink,
                            visualDensity: VisualDensity.compact,
                          ),
                          icon: const Icon(
                            Icons.play_arrow_outlined,
                            size: 18,
                          ),
                          label: Text(
                            _lastSavedItinerary!.isCompleted
                                ? 'Último roteiro'
                                : 'Acompanhar atual',
                          ),
                        ),
                        TextButton.icon(
                          onPressed: _openHistoryScreen,
                          style: TextButton.styleFrom(
                            foregroundColor: AppTheme.ink,
                            visualDensity: VisualDensity.compact,
                          ),
                          icon: const Icon(Icons.history, size: 18),
                          label: Text('Meus roteiros (${_history.length})'),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildTypingScreen() {
    return SingleChildScrollView(
      key: const ValueKey('screen_typing'),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
        const PrintLabel('01 / a vontade é sua'),
        const SizedBox(height: 8),
        const PosterSectionMark(),
        const SizedBox(height: 14),
        Text('O que você quer\nfazer hoje?', style: AppTheme.display(36)),
        const SizedBox(height: 18),
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: _textController,
          builder: (context, value, _) {
            final hasText = value.text.trim().isNotEmpty;
            return TextField(
              controller: _textController,
              focusNode: _typingFocusNode,
              maxLines: 4,
              minLines: 3,
              textInputAction: TextInputAction.done,
              onSubmitted: (val) {
                if (val.trim().isNotEmpty) {
                  _enterConfigureFrom(
                    _HomeScreenStateMode.typing,
                    surprise: false,
                  );
                }
              },
              style: const TextStyle(fontSize: 16, color: AppTheme.ink),
              decoration: InputDecoration(
                filled: true,
                fillColor: AppTheme.paper,
                hintText:
                    'Ex.: Quero visitar um museu acessível e tomar um café...',
                suffixIcon: hasText
                    ? IconButton(
                        tooltip: 'Limpar',
                        icon: const Icon(Icons.close, size: 18),
                        onPressed: () {
                          _lastHeardWords = '';
                          _textController.clear();
                        },
                      )
                    : null,
              ),
            );
          },
        ),
        const SizedBox(height: 20),
        const Text(
          'Sugestões',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: AppTheme.mutedInk,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _quickPrompts.map((prompt) {
            return ActionChip(
              label: Text(prompt, style: const TextStyle(fontSize: 13.5)),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
              onPressed: () {
                _textController.text = prompt;
                _enterConfigureFrom(
                  _HomeScreenStateMode.typing,
                  surprise: false,
                );
              },
            );
          }).toList(),
        ),
        const SizedBox(height: 26),
        const PrintLabel('Escolha o seu rolê'),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text('Qual é a boa de hoje?', style: AppTheme.display(26)),
            const PosterSparkle(size: 22, color: AppTheme.coral),
            const PosterSparkle(size: 14, color: AppTheme.sky),
          ],
        ),
        const SizedBox(height: 14),
        for (final option in _moodOptions) ...[
          DiscoveryCard(
            compact: true,
            label: option.label,
            caption: option.caption,
            color: option.color,
            onTap: () {
              _textController.text = option.prompt;
              _enterConfigureFrom(
                _HomeScreenStateMode.typing,
                surprise: false,
              );
            },
          ),
          const SizedBox(height: 12),
        ],
      ],
      ),
    );
  }

  Widget _buildConfigureWizard() {
    final progress = (_configPage + 1) / _totalConfigPages;

    return Column(
      key: const ValueKey('screen_configure'),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 5,
              // cardBorder tem a mesma cor de primary: a barra parecia sempre cheia.
              backgroundColor: AppTheme.primary.withValues(alpha: .12),
              color: AppTheme.primary,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: PageView(
            controller: _configPageController,
            onPageChanged: (index) => setState(() => _configPage = index),
            children: [
              if (_surpriseMeMode) _buildMoodStep(),
              _buildLocationStep(),
              _buildAccessibilityStep(),
              _buildBudgetStep(),
              _buildTransportStep(),
              _buildStopsAndDateStep(),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStepFrame({
    Key? key,
    required String title,
    required String subtitle,
    required Widget child,
  }) {
    return SingleChildScrollView(
      key: key,
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PrintLabel(
            'Seu passeio / etapa ${_configPage + 1} de $_totalConfigPages',
          ),
          const SizedBox(height: 8),
          const PosterSectionMark(),
          const SizedBox(height: 12),
          Text(title, style: AppTheme.display(34)),
          const SizedBox(height: 6),
          Text(
            subtitle,
            style: const TextStyle(
              fontSize: 14,
              color: AppTheme.mutedInk,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 24),
          child,
        ],
      ),
    );
  }

  Widget _buildMoodStep() {
    return _buildStepFrame(
      key: const ValueKey('step_mood'),
      title: 'Qual é a boa de hoje?',
      subtitle:
          'Escolha um estilo para guiar a surpresa ou siga em "Surpresa total".',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SelectableTile(
            key: const ValueKey('mood_surprise_all'),
            title: 'Surpresa total',
            subtitle: 'Deixe o app combinar lugares variados para você',
            selected: _selectedSurpriseMoodPrompt == null,
            onTap: () => setState(() => _selectedSurpriseMoodPrompt = null),
          ),
          const SizedBox(height: 14),
          for (final option in _moodOptions) ...[
            DiscoveryCard(
              key: ValueKey('mood_${option.label}'),
              compact: true,
              selected: _selectedSurpriseMoodPrompt == option.prompt,
              label: option.label,
              caption: option.caption,
              color: option.color,
              onTap: () => setState(() {
                _selectedSurpriseMoodPrompt =
                    _selectedSurpriseMoodPrompt == option.prompt
                        ? null
                        : option.prompt;
              }),
            ),
            const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }

  Widget _buildLocationStep() {
    return _buildStepFrame(
      key: const ValueKey('step_location'),
      title: 'De onde você vai sair?',
      subtitle: 'Use seu GPS atual ou escolha um ponto manualmente no mapa.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SelectableTile(
            key: const ValueKey('loc_gps'),
            title: 'Meu GPS',
            subtitle: _loadingLocation
                ? 'Obtendo localização atual...'
                : (_gpsResult?.statusMessage ?? 'Usar localização atual'),
            selected: _locationSource == _LocationSource.gps,
            onTap: () {
              setState(() => _locationSource = _LocationSource.gps);
              if (_gpsResult == null) _refreshLocation();
            },
            trailing: _locationSource == _LocationSource.gps
                ? IconButton(
                    tooltip: 'Atualizar GPS',
                    icon: const Icon(Icons.refresh, size: 20),
                    onPressed: _loadingLocation ? null : _refreshLocation,
                  )
                : null,
          ),
          const SizedBox(height: 12),
          _SelectableTile(
            key: const ValueKey('loc_manual'),
            title: 'Inserir ponto manualmente',
            subtitle: _manualPoint?.label ??
                'Toque para marcar o ponto de saída no mapa',
            selected: _locationSource == _LocationSource.manual,
            onTap: _pickManualLocation,
            trailing: const Icon(Icons.chevron_right_rounded),
          ),
        ],
      ),
    );
  }

  Widget _buildAccessibilityStep() {
    return _buildStepFrame(
      key: const ValueKey('step_accessibility'),
      title: 'Precisa de acessibilidade?',
      subtitle:
          'Quando ativado, removemos locais sem rampa ou sem selo de acessibilidade.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SelectableTile(
            key: const ValueKey('acc_yes'),
            title: 'Sim, exigir acessibilidade',
            subtitle: 'Apenas locais com rampa e selo confirmado/parcial',
            selected: _accessible,
            onTap: () => setState(() => _accessible = true),
          ),
          const SizedBox(height: 12),
          _SelectableTile(
            key: const ValueKey('acc_no'),
            title: 'Não é obrigatório',
            subtitle: 'Mostrar todas as opções disponíveis',
            selected: !_accessible,
            onTap: () => setState(() => _accessible = false),
          ),
        ],
      ),
    );
  }

  Widget _buildBudgetStep() {
    return _buildStepFrame(
      key: const ValueKey('step_budget'),
      title: 'Qual o orçamento total?',
      subtitle: 'Soma estimada para todas as paradas do passeio.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final option in _budgetOptions) ...[
            _SelectableTile(
              key: ValueKey('budget_${option.value}'),
              title: option.label,
              subtitle: option.subtitle,
              selected: _budget == option.value,
              onTap: () => setState(() => _budget = option.value),
            ),
            const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }

  Widget _buildTransportStep() {
    return _buildStepFrame(
      key: const ValueKey('step_transport'),
      title: 'Como vai se deslocar?',
      subtitle: 'Usamos essa escolha para estimar o tempo entre as paradas.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final mode in TransportMode.values) ...[
            _SelectableTile(
              key: ValueKey('transport_${mode.apiValue}'),
              title: mode.label,
              subtitle: switch (mode) {
                TransportMode.aPe => 'Ideal para trajetos curtos e tranquilos',
                TransportMode.bicicleta => 'Mais alcance pela cidade',
                TransportMode.transportePublico => 'Ônibus ou metrô',
                TransportMode.carro => 'Carro próprio ou aplicativo',
              },
              selected: _transport == mode,
              onTap: () => setState(() => _transport = mode),
            ),
            const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }

  Widget _buildStopsAndDateStep() {
    final summaryChips = <String>[
      _locationSource == _LocationSource.manual && _manualPoint != null
          ? 'Ponto manual'
          : 'Meu GPS',
      if (_accessible) 'Acessível',
      _budgetShortLabel(),
      if (_transport != null) _transport!.label,
    ];

    return _buildStepFrame(
      key: const ValueKey('step_stops_date'),
      title: 'Quantas paradas e quando?',
      subtitle: _surpriseMeMode
          ? (_selectedSurpriseMoodPrompt != null
              ? 'Rolê escolhido: “$_selectedSurpriseMoodPrompt”'
              : 'Modo Me surpreenda ativado — pronto para montar seu roteiro.')
          : 'Pedido: “${_textController.text.trim()}”',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Número máximo de paradas',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: AppTheme.ink,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: List.generate(5, (i) {
              final count = i + 1;
              final selected = _maxStops == count;
              return Expanded(
                child: Padding(
                  padding: EdgeInsets.only(right: i < 4 ? 8 : 0),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    decoration: BoxDecoration(
                      color: selected ? AppTheme.primary : AppTheme.paper,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: selected ? AppTheme.primary : AppTheme.cardBorder,
                      ),
                    ),
                    child: Material(
                      type: MaterialType.transparency,
                      borderRadius: BorderRadius.circular(12),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => setState(() => _maxStops = count),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          child: Center(
                            child: Text(
                              '$count',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w600,
                                color: selected ? AppTheme.paper : AppTheme.ink,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
          const SizedBox(height: 24),
          const Text(
            'Data do passeio',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: AppTheme.ink,
            ),
          ),
          const SizedBox(height: 10),
          _SelectableTile(
            key: const ValueKey('step_date_picker'),
            title: _formatFriendlyDate(_selectedDate),
            subtitle: 'Toque para alterar a data',
            selected: true,
            onTap: _pickDate,
            trailing: const Icon(Icons.calendar_today_outlined, size: 19),
          ),
          const SizedBox(height: 22),
          const Text(
            'Resumo das suas escolhas',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppTheme.mutedInk,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: summaryChips
                .map(
                  (label) => Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.paper,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: AppTheme.cardBorder),
                    ),
                    child: Text(
                      label,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.ink,
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
        ],
      ),
    );
  }
}

class _SelectableTile extends StatelessWidget {
  const _SelectableTile({
    super.key,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
    this.trailing,
  });

  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      decoration: BoxDecoration(
        color: selected ? AppTheme.sky : AppTheme.paper,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: selected ? AppTheme.primary : AppTheme.cardBorder,
          width: selected ? 1.8 : 1.2,
        ),
        boxShadow: selected
            ? const [BoxShadow(color: AppTheme.primary, offset: Offset(0, 3))]
            : null,
      ),
      child: Material(
        type: MaterialType.transparency,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          splashColor: AppTheme.primary.withValues(alpha: 0.10),
          highlightColor: AppTheme.primary.withValues(alpha: 0.06),
          hoverColor: AppTheme.primary.withValues(alpha: 0.05),
          focusColor: AppTheme.primary.withValues(alpha: 0.06),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: selected ? AppTheme.primary : AppTheme.ink,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppTheme.mutedInk,
                        ),
                      ),
                    ],
                  ),
                ),
                if (trailing != null)
                  trailing!
                else if (selected)
                  const Icon(
                    Icons.check_circle_rounded,
                    color: AppTheme.primary,
                    size: 22,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
