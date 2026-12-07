import '../widgets/tactile_button.dart';
import 'dart:async';

import 'package:flutter/material.dart';

import '../config.dart';
import '../models/itinerary.dart';
import '../models/place.dart';
import '../models/request_parser.dart';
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

/// voice/typing: o pedido. confirm: uma tela só com o que entendemos (substitui as 5 etapas).
/// generating: espera com etapas. noResults: nenhum lugar, com correções rápidas.
enum _HomeScreenStateMode { voice, typing, confirm, generating, noResults }

/// Campos que vieram do texto do pedido: ficam em destaque na confirmação.
enum _ParsedField { accessible, budget, transport, stops, date }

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

  _HomeScreenStateMode _mode = _HomeScreenStateMode.voice;
  _HomeScreenStateMode _previousBeforeConfirm = _HomeScreenStateMode.voice;
  bool _surpriseMeMode = false;
  Set<_ParsedField> _fromText = {};
  ParsedRequest _parsed = const ParsedRequest();
  bool _usedLastRequest = false;

  // Tela de espera: etapas avançam por tempo (a API responde de uma vez) e, se demorar,
  // explicamos que o servidor pode estar acordando. Cancelar invalida a resposta pendente.
  int _generatingStep = 0;
  bool _generatingSlow = false;
  final List<Timer> _generatingTimers = [];
  int _requestToken = 0;

  String _noResultsMessage = '';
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
    _cancelGeneratingTimers();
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
    _enterConfirmFrom(_HomeScreenStateMode.voice, surprise: false);
  }

  Future<void> _toggleVoice() async {
    if (_isListening) {
      _silenceAdvanceTimer?.cancel();
      await _voiceService.stopListening();
      if (!mounted) return;
      final full = _textController.text.trim();
      if (full.isNotEmpty) {
        _voiceAdvanceTriggered = true;
        _enterConfirmFrom(_HomeScreenStateMode.voice, surprise: false);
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
    _enterConfirmFrom(_HomeScreenStateMode.voice, surprise: true);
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
      _fromText = {};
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

  void _enterConfirmFrom(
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
      _previousBeforeConfirm = source;
      _surpriseMeMode = surprise;
      _selectedSurpriseMoodPrompt = null;
      if (surprise) {
        _lastHeardWords = '';
        _textController.clear();
      }
      _prefillFromText();
      _mode = _HomeScreenStateMode.confirm;
    });
  }

  /// Valores iniciais da confirmação: os do último roteiro (ou o padrão) e, por cima, o que o
  /// texto do pedido diz. O que veio do texto fica em destaque.
  void _prefillFromText() {
    final last = _lastSavedItinerary?.request;
    _usedLastRequest = last != null;
    _budget = last?.budget ?? 100.0;
    _transport = last?.transport ?? TransportMode.aPe;
    _maxStops = last?.maxStops ?? 4;
    _accessible = last?.accessible ?? false;
    _selectedDate = DateTime.now();

    _parsed = _surpriseMeMode
        ? const ParsedRequest()
        : parseRequestText(_textController.text);
    final fields = <_ParsedField>{};
    if (_parsed.accessible) {
      _accessible = true;
      fields.add(_ParsedField.accessible);
    }
    if (_parsed.budgetCap != null) {
      _budget = _parsed.budgetCap!;
      fields.add(_ParsedField.budget);
    }
    if (_parsed.transport != null) {
      _transport = _parsed.transport;
      fields.add(_ParsedField.transport);
    }
    if (_parsed.maxStops != null) {
      _maxStops = _parsed.maxStops!;
      fields.add(_ParsedField.stops);
    }
    if (_parsed.date != null) {
      _selectedDate = _parsed.date!;
      fields.add(_ParsedField.date);
    }
    _fromText = fields;
  }

  void _handleConfirmBack() {
    setState(() {
      _mode = _previousBeforeConfirm;
      _voiceStatus = null;
    });
  }

  void _editRequestText() {
    _openTypingScreen();
  }

  void _cancelGeneratingTimers() {
    for (final timer in _generatingTimers) {
      timer.cancel();
    }
    _generatingTimers.clear();
  }

  void _cancelGenerating() {
    _requestToken++;
    _cancelGeneratingTimers();
    setState(() {
      _submitting = false;
      _mode = _HomeScreenStateMode.confirm;
    });
  }

  Future<T?> _showOptionsSheet<T>({
    required String title,
    String? note,
    required List<({T value, String title, String subtitle})> options,
    required bool Function(T value) isSelected,
  }) {
    return showModalBottomSheet<T>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: AppTheme.background,
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(ctx).height * .8,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(title, style: AppTheme.display(26)),
                if (note != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    note,
                    style: const TextStyle(
                      fontSize: 14,
                      height: 1.4,
                      color: AppTheme.mutedInk,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                for (final option in options) ...[
                  _SelectableTile(
                    title: option.title,
                    subtitle: option.subtitle,
                    selected: isSelected(option.value),
                    onTap: () => Navigator.of(ctx).pop(option.value),
                  ),
                  const SizedBox(height: 10),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openLocationSheet() async {
    final choice = await _showOptionsSheet<_LocationSource>(
      title: 'De onde você vai sair?',
      options: [
        (
          value: _LocationSource.gps,
          title: 'Minha localização',
          subtitle: _gpsResult?.statusMessage ?? 'Usar o GPS do aparelho',
        ),
        (
          value: _LocationSource.manual,
          title: 'Escolher no mapa',
          subtitle: _manualPoint?.label ?? 'Marcar o ponto de saída no mapa',
        ),
      ],
      isSelected: (value) => value == _locationSource,
    );
    if (!mounted || choice == null) return;
    if (choice == _LocationSource.manual) {
      await _pickManualLocation();
    } else {
      setState(() => _locationSource = _LocationSource.gps);
      if (_gpsResult == null || !_gpsResult!.isFromGps) _refreshLocation();
    }
  }

  Future<void> _openBudgetSheet() async {
    final cap = _parsed.budgetCap;
    final choice = await _showOptionsSheet<double>(
      title: 'Quanto quer gastar?',
      note: cap != null
          ? 'Seu pedido diz ${cap == 0 ? '"sem gastar"' : 'até R\$ ${cap.round()}'}. '
              'O roteiro respeita o que você escreveu; para mudar, edite o texto.'
          : 'Soma estimada de todas as paradas.',
      options: [
        for (final option in _budgetOptions)
          (value: option.value, title: option.label, subtitle: option.subtitle),
      ],
      isSelected: (value) => value == _budget,
    );
    if (!mounted || choice == null) return;
    setState(() {
      _budget = choice;
      _fromText.remove(_ParsedField.budget);
    });
  }

  Future<void> _openTransportSheet() async {
    final choice = await _showOptionsSheet<TransportMode>(
      title: 'Como vai se deslocar?',
      note: 'Usamos para estimar o tempo entre as paradas.',
      options: [
        for (final mode in TransportMode.values)
          (
            value: mode,
            title: mode.label,
            subtitle: switch (mode) {
              TransportMode.aPe => 'Trajetos curtos e tranquilos',
              TransportMode.bicicleta => 'Mais alcance pela cidade',
              TransportMode.transportePublico => 'Ônibus ou metrô',
              TransportMode.carro => 'Carro próprio ou aplicativo',
            },
          ),
      ],
      isSelected: (value) => value == _transport,
    );
    if (!mounted || choice == null) return;
    setState(() {
      _transport = choice;
      _fromText.remove(_ParsedField.transport);
    });
  }

  Future<void> _openStopsSheet() async {
    final choice = await _showOptionsSheet<int>(
      title: 'Quantas paradas?',
      options: [
        for (var count = 1; count <= 5; count++)
          (
            value: count,
            title: _stopsLabel(count),
            subtitle: switch (count) {
              1 => 'Um lugar só, sem pressa',
              2 || 3 => 'Um passeio de meio período',
              _ => 'Para aproveitar o dia',
            },
          ),
      ],
      isSelected: (value) => value == _maxStops,
    );
    if (!mounted || choice == null) return;
    setState(() {
      _maxStops = choice;
      _fromText.remove(_ParsedField.stops);
    });
  }

  void _toggleAccessibility() {
    if (_accessible && _parsed.accessible) {
      showTopNotification(
        context,
        'Seu pedido fala em acessibilidade, então o filtro fica ligado. Para tirar, edite o texto.',
      );
      return;
    }
    setState(() => _accessible = !_accessible);
  }

  String _stopsLabel(int count) => count == 1 ? '1 parada' : '$count paradas';

  String get _startingPreview {
    if (_locationSource == _LocationSource.manual && _manualPoint != null) {
      return _manualPoint!.label;
    }
    if (_loadingLocation) return 'Obtendo sua localização…';
    if (_gpsResult == null) return 'Sua localização';
    return _gpsResult!.isFromGps
        ? 'Sua localização atual'
        : 'Centro de Porto Alegre (sem GPS)';
  }

  Future<bool> _pickDate() async {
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
    if (picked == null || !mounted) return false;
    setState(() {
      _selectedDate = picked;
      _fromText.remove(_ParsedField.date);
    });
    return true;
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

  bool get _canGenerate {
    if (_mode != _HomeScreenStateMode.confirm &&
        _mode != _HomeScreenStateMode.noResults) {
      return false;
    }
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

  static const List<String> _generatingSteps = [
    'Lendo seu pedido',
    'Vendo a previsão do tempo',
    'Escolhendo os lugares',
    'Calculando distâncias e custo',
  ];

  void _startGeneratingProgress() {
    _cancelGeneratingTimers();
    _generatingStep = 0;
    _generatingSlow = false;
    void at(int ms, VoidCallback change) {
      _generatingTimers.add(Timer(Duration(milliseconds: ms), () {
        if (mounted && _mode == _HomeScreenStateMode.generating) {
          setState(change);
        }
      }));
    }

    at(700, () => _generatingStep = 1);
    at(1800, () => _generatingStep = 2);
    at(4000, () => _generatingStep = 3);
    // O plano gratuito do Render "dorme": a primeira requisição leva até ~50 s.
    at(9000, () => _generatingSlow = true);
  }

  Future<void> _generateItinerary() async {
    if (_submitting || !_canGenerate) return;

    if (!await _confirmIfActiveItinerary()) return;
    if (!mounted) return;

    final token = ++_requestToken;
    setState(() {
      _submitting = true;
      _mode = _HomeScreenStateMode.generating;
    });
    _startGeneratingProgress();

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
      if (!mounted || token != _requestToken) return; // cancelado
      _cancelGeneratingTimers();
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
      if (!mounted || token != _requestToken) return;
      if (error.statusCode == 404) {
        setState(() {
          _noResultsMessage = error.message;
          _mode = _HomeScreenStateMode.noResults;
        });
      } else {
        setState(() => _mode = _HomeScreenStateMode.confirm);
        _showErrorDialog(error.message,
            connectionProblem: error.statusCode == null);
      }
    } catch (_) {
      if (!mounted || token != _requestToken) return;
      setState(() => _mode = _HomeScreenStateMode.confirm);
      _showErrorDialog('Erro inesperado ao gerar seu itinerário.');
    } finally {
      if (mounted && token == _requestToken) {
        _cancelGeneratingTimers();
        setState(() => _submitting = false);
      }
    }
  }

  /// Correções de um toque para "nenhum lugar", a partir do motivo que a API devolve
  /// (`explain_no_candidates` no backend). Só oferece o que a API vai de fato aceitar: se o
  /// texto pede "sem gastar", aumentar o orçamento na tela não mudaria nada.
  List<({String title, String subtitle, Future<void> Function() apply})>
      _quickFixes() {
    final reason = normalizeText(_noResultsMessage);
    final fixes =
        <({String title, String subtitle, Future<void> Function() apply})>[];

    if (reason.contains('orcamento') && _budget < 500) {
      final next = _budgetOptions
          .map((o) => o.value)
          .firstWhere((v) => v > _budget, orElse: () => 500);
      final cap = _parsed.budgetCap;
      if (cap == null || cap >= next) {
        final label = next >= 500
            ? 'Liberar o orçamento'
            : 'Aceitar até R\$ ${next.round()}';
        fixes.add((
          title: label,
          subtitle: _budget == 0
              ? 'Inclui lugares com preço não informado'
              : 'Mais lugares entram no roteiro',
          apply: () async {
            setState(() => _budget = next);
            await _generateItinerary();
          },
        ));
      }
    }
    if (reason.contains('chuva') || reason.contains('data')) {
      fixes.add((
        title: 'Escolher outra data',
        subtitle: reason.contains('chuva')
            ? 'Em um dia sem chuva, parques e praças voltam'
            : 'Outros lugares abrem em outros dias',
        apply: () async {
          if (await _pickDate()) await _generateItinerary();
        },
      ));
    }
    if (_maxStops > 1 && fixes.isEmpty) {
      fixes.add((
        title: 'Tentar com menos paradas',
        subtitle: 'Fica mais fácil achar lugares que combinam',
        apply: () async {
          setState(() => _maxStops = (_maxStops - 2).clamp(1, 5));
          await _generateItinerary();
        },
      ));
    }
    return fixes;
  }

  void _showErrorDialog(String message, {bool connectionProblem = false}) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Não foi possível gerar o roteiro'),
        content: Text(message),
        actions: [
          // Modo simulado só ajuda quando a API está fora do ar, não para filtros.
          if (connectionProblem &&
              !_useMock &&
              widget.apiServiceOverride == null)
            TextButton(
              onPressed: () async {
                Navigator.of(ctx).pop();
                await _feedbackService.setUseMock(true);
                if (!mounted) return;
                setState(() => _useMock = true);
                showTopNotification(
                  context,
                  'Modo simulado ativado! Toque em "Gerar roteiro" novamente.',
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

    if (_mode == _HomeScreenStateMode.generating) {
      return AppBar(automaticallyImplyLeading: false);
    }

    if (_mode == _HomeScreenStateMode.noResults) {
      return AppBar(
        automaticallyImplyLeading: false,
        leading: IconButton(
          tooltip: 'Voltar ao pedido',
          onPressed: () => setState(() => _mode = _HomeScreenStateMode.confirm),
          icon: const Icon(Icons.arrow_back_rounded, size: 26),
        ),
      );
    }

    return AppBar(
      automaticallyImplyLeading: false,
      leading: IconButton(
        tooltip: _mode == _HomeScreenStateMode.confirm
            ? 'Voltar'
            : 'Encerrar e voltar para a home',
        onPressed: _mode == _HomeScreenStateMode.confirm
            ? _handleConfirmBack
            : _confirmCancelToHome,
        icon: Icon(
          _mode == _HomeScreenStateMode.confirm
              ? Icons.arrow_back_rounded
              : Icons.close_rounded,
          size: 26,
        ),
      ),
      title: _mode == _HomeScreenStateMode.confirm
          ? const PrintLabel('Seu pedido')
          : null,
      centerTitle: true,
      actions: [
        if (_mode == _HomeScreenStateMode.confirm)
          IconButton(
            tooltip: 'Encerrar e voltar para a home',
            onPressed: _confirmCancelToHome,
            icon: const Icon(Icons.close_rounded, size: 26),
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
                      ? () => _enterConfirmFrom(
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

    if (_mode == _HomeScreenStateMode.confirm) {
      return SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
          decoration: BoxDecoration(
            color: AppTheme.background,
            border: Border(
              top: BorderSide(color: AppTheme.primary.withValues(alpha: .12)),
            ),
          ),
          child: SizedBox(
            width: double.infinity,
            child: TactileButton.icon(
              key: const ValueKey('generate-itinerary'),
              onPressed: _submitting ? null : _generateItinerary,
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
              icon: const Icon(Icons.route_outlined, size: 20),
              label: Text(
                'Gerar roteiro',
                style: AppTheme.display(20),
              ),
            ),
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
                _HomeScreenStateMode.confirm => _buildConfirmScreen(),
                _HomeScreenStateMode.generating => _buildGeneratingScreen(),
                _HomeScreenStateMode.noResults => _buildNoResultsScreen(),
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
                    _enterConfirmFrom(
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
                  _enterConfirmFrom(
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
                _enterConfirmFrom(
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

  Widget _buildConfirmScreen() {
    final requestText = _textController.text.trim();
    final hasHighlights = _fromText.isNotEmpty;
    return SingleChildScrollView(
      key: const ValueKey('screen_confirm'),
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_surpriseMeMode) ...[
            Text('Qual é a boa de hoje?', style: AppTheme.display(30)),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _ConfirmChip(
                  key: const ValueKey('mood_surprise_all'),
                  label: 'Surpresa total',
                  highlighted: _selectedSurpriseMoodPrompt == null,
                  onTap: () =>
                      setState(() => _selectedSurpriseMoodPrompt = null),
                ),
                for (final option in _moodOptions)
                  _ConfirmChip(
                    key: ValueKey('mood_${option.label}'),
                    label: option.label,
                    highlighted: _selectedSurpriseMoodPrompt == option.prompt,
                    onTap: () => setState(
                      () => _selectedSurpriseMoodPrompt = option.prompt,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 24),
            Text('E o resto, tudo certo?', style: AppTheme.display(26)),
          ] else ...[
            _RequestQuote(
              text: requestText,
              fromVoice: _previousBeforeConfirm == _HomeScreenStateMode.voice,
              onEdit: _editRequestText,
            ),
            const SizedBox(height: 22),
            Text('Entendi assim. Tudo certo?', style: AppTheme.display(30)),
          ],
          const SizedBox(height: 4),
          const Text(
            'Toque em um item para mudar.',
            style: TextStyle(fontSize: 15, color: AppTheme.mutedInk),
          ),
          const SizedBox(height: 16),
          _ConfirmRow(
            key: const ValueKey('confirm_location'),
            icon: Icons.place_outlined,
            label: 'Saindo de',
            value: _startingPreview,
            onTap: _openLocationSheet,
          ),
          const SizedBox(height: 10),
          _ConfirmRow(
            key: const ValueKey('step_date_picker'),
            icon: Icons.calendar_today_outlined,
            label: 'Quando',
            value: _formatFriendlyDate(_selectedDate),
            highlighted: _fromText.contains(_ParsedField.date),
            onTap: _pickDate,
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _ConfirmChip(
                key: const ValueKey('confirm_transport'),
                label: _transport?.label ?? 'Transporte',
                icon: switch (_transport) {
                  TransportMode.aPe => Icons.directions_walk,
                  TransportMode.bicicleta => Icons.directions_bike,
                  TransportMode.transportePublico =>
                    Icons.directions_bus_outlined,
                  TransportMode.carro => Icons.directions_car_outlined,
                  null => Icons.route_outlined,
                },
                highlighted: _fromText.contains(_ParsedField.transport),
                onTap: _openTransportSheet,
              ),
              _ConfirmChip(
                key: const ValueKey('confirm_budget'),
                label: _budget == 0
                    ? 'Só gratuito'
                    : _budget >= 500
                        ? 'Orçamento livre'
                        : 'Até R\$ ${_budget.round()}',
                icon: Icons.payments_outlined,
                highlighted: _fromText.contains(_ParsedField.budget),
                onTap: _openBudgetSheet,
              ),
              _ConfirmChip(
                key: const ValueKey('confirm_stops'),
                label: _stopsLabel(_maxStops),
                icon: Icons.format_list_numbered,
                highlighted: _fromText.contains(_ParsedField.stops),
                onTap: _openStopsSheet,
              ),
              _ConfirmChip(
                key: const ValueKey('confirm_accessible'),
                label: _accessible ? 'Acessível' : '+ Acessibilidade',
                icon: Icons.accessible,
                dashed: !_accessible,
                highlighted: _fromText.contains(_ParsedField.accessible),
                selected: _accessible,
                onTap: _toggleAccessibility,
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            [
              if (hasHighlights) 'Em destaque: o que veio do seu pedido.',
              _usedLastRequest
                  ? 'O resto repete o seu último roteiro.'
                  : 'O resto é o padrão.',
            ].join(' '),
            style: const TextStyle(
              fontSize: 14,
              height: 1.45,
              color: AppTheme.mutedInk,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGeneratingScreen() {
    final summary = [
      if (_transport != null) _transport!.label,
      _budget == 0
          ? 'só gratuito'
          : _budget >= 500
              ? 'orçamento livre'
              : 'até R\$ ${_budget.round()}',
      _formatFriendlyDate(_selectedDate).toLowerCase(),
    ].join(' · ');
    final request = _surpriseMeMode
        ? (_selectedSurpriseMoodPrompt ?? 'Surpresa total')
        : _textController.text.trim();

    return SingleChildScrollView(
      key: const ValueKey('screen_generating'),
      padding: const EdgeInsets.fromLTRB(28, 24, 28, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: AppTheme.sky,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppTheme.primary, width: 2),
              boxShadow: const [
                BoxShadow(color: AppTheme.primary, offset: Offset(0, 4)),
              ],
            ),
            child: const Icon(Icons.route_outlined, size: 36),
          ),
          const SizedBox(height: 28),
          Semantics(
            liveRegion: true,
            child: Text('Montando seu passeio', style: AppTheme.display(32)),
          ),
          const SizedBox(height: 8),
          Text(
            request.isEmpty ? summary : '“$request”\n$summary',
            style: const TextStyle(
              fontSize: 16,
              height: 1.45,
              color: AppTheme.mutedInk,
            ),
          ),
          const SizedBox(height: 28),
          for (var i = 0; i < _generatingSteps.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 18),
              child: _GeneratingStep(
                label: _generatingSteps[i],
                state: i < _generatingStep
                    ? _StepState.done
                    : i == _generatingStep
                        ? _StepState.active
                        : _StepState.pending,
              ),
            ),
          if (_generatingSlow) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.primary, width: 2),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Está demorando um pouco mais',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'O servidor estava em repouso e está acordando. '
                    'Leva até 1 minuto, só na primeira vez.',
                    style: TextStyle(
                      fontSize: 15,
                      height: 1.45,
                      color: AppTheme.mutedInk,
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          Center(
            child: TextButton(
              onPressed: _cancelGenerating,
              style: TextButton.styleFrom(
                foregroundColor: AppTheme.ink,
                minimumSize: const Size(88, 48),
              ),
              child: const Text(
                'Cancelar',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  decoration: TextDecoration.underline,
                  decorationColor: AppTheme.accent,
                  decorationThickness: 2,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNoResultsScreen() {
    final fixes = _quickFixes();
    return SingleChildScrollView(
      key: const ValueKey('screen_no_results'),
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: AppTheme.pink,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppTheme.primary, width: 2),
              ),
              child: const Icon(Icons.search_off_rounded, size: 30),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Não achamos lugares para esse pedido',
            style: AppTheme.display(30),
          ),
          const SizedBox(height: 10),
          Text(
            _noResultsMessage,
            style: const TextStyle(fontSize: 16, height: 1.5),
          ),
          if (fixes.isNotEmpty) ...[
            const SizedBox(height: 24),
            const PrintLabel('Tente assim'),
            const SizedBox(height: 10),
            for (final fix in fixes) ...[
              _QuickFixButton(
                title: fix.title,
                subtitle: fix.subtitle,
                onTap: _submitting ? null : fix.apply,
              ),
              const SizedBox(height: 10),
            ],
          ],
          const SizedBox(height: 18),
          Center(
            child: TextButton(
              onPressed: () =>
                  setState(() => _mode = _HomeScreenStateMode.confirm),
              style: TextButton.styleFrom(
                foregroundColor: AppTheme.ink,
                minimumSize: const Size(88, 48),
              ),
              child: const Text(
                'Editar o pedido',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  decoration: TextDecoration.underline,
                  decorationColor: AppTheme.accent,
                  decorationThickness: 2,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// O pedido do usuário, com atalho para editar o texto.
class _RequestQuote extends StatelessWidget {
  const _RequestQuote({
    required this.text,
    required this.fromVoice,
    required this.onEdit,
  });

  final String text;
  final bool fromVoice;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.primary, width: 2),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(
              fromVoice ? Icons.mic_none_rounded : Icons.edit_note_rounded,
              size: 22,
              color: AppTheme.accent,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '“$text”',
                  style: const TextStyle(fontSize: 16, height: 1.4),
                ),
                TextButton(
                  onPressed: onEdit,
                  style: TextButton.styleFrom(
                    foregroundColor: AppTheme.ink,
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(0, 40),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: const Text(
                    'Editar texto',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      decoration: TextDecoration.underline,
                      decorationColor: AppTheme.accent,
                      decorationThickness: 2,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Linha tocável da confirmação (saída, data).
class _ConfirmRow extends StatelessWidget {
  const _ConfirmRow({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
    this.highlighted = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '$label: $value. Toque para mudar.',
      excludeSemantics: true,
      child: Material(
        color: highlighted ? AppTheme.sky : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: AppTheme.primary, width: 2),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 60),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: AppTheme.pink,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(icon, size: 19, color: AppTheme.primary),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          label,
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppTheme.mutedInk,
                          ),
                        ),
                        Text(
                          value,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Chip da confirmação. Em destaque (azul) quando o valor veio do pedido.
class _ConfirmChip extends StatelessWidget {
  const _ConfirmChip({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.highlighted = false,
    this.selected = false,
    this.dashed = false,
  });

  final String label;
  final VoidCallback onTap;
  final IconData? icon;
  final bool highlighted;
  final bool selected;
  final bool dashed;

  @override
  Widget build(BuildContext context) {
    final color = dashed ? AppTheme.mutedInk : AppTheme.primary;
    return Semantics(
      button: true,
      selected: highlighted || selected,
      child: Material(
        color: highlighted
            ? AppTheme.sky
            : dashed
                ? Colors.transparent
                : Colors.white,
        shape: StadiumBorder(
          side: BorderSide(
            color: color,
            width: dashed ? 1.5 : 2,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 17, color: color),
                    const SizedBox(width: 6),
                  ],
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: highlighted || selected
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: color,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

enum _StepState { done, active, pending }

class _GeneratingStep extends StatelessWidget {
  const _GeneratingStep({required this.label, required this.state});

  final String label;
  final _StepState state;

  @override
  Widget build(BuildContext context) {
    final Widget marker = switch (state) {
      _StepState.done => Container(
          width: 28,
          height: 28,
          decoration: const BoxDecoration(
            color: AppTheme.primary,
            shape: BoxShape.circle,
          ),
          child: const Icon(Icons.check_rounded, size: 18, color: Colors.white),
        ),
      _StepState.active => const SizedBox(
          width: 28,
          height: 28,
          child: CircularProgressIndicator(
            strokeWidth: 3,
            color: AppTheme.accent,
            backgroundColor: AppTheme.pink,
          ),
        ),
      _StepState.pending => Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: AppTheme.primary.withValues(alpha: .25),
              width: 2,
            ),
          ),
        ),
    };
    return Row(
      children: [
        marker,
        const SizedBox(width: 14),
        Expanded(
          child: Text(
            state == _StepState.active ? '$label…' : label,
            style: TextStyle(
              fontSize: 17,
              fontWeight: state == _StepState.active
                  ? FontWeight.w700
                  : FontWeight.w400,
              color: state == _StepState.pending
                  ? AppTheme.mutedInk
                  : AppTheme.ink,
            ),
          ),
        ),
      ],
    );
  }
}

class _QuickFixButton extends StatelessWidget {
  const _QuickFixButton({
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return TactileSurface(
      enabled: onTap != null,
      child: Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: AppTheme.primary, width: 2),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: const TextStyle(
                          fontSize: 14,
                          color: AppTheme.mutedInk,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SelectableTile extends StatelessWidget {
  const _SelectableTile({
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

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
                if (selected)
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
