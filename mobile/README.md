# T4 — Mobile (`mobile/`)

Cliente Flutter do Fluxo 2 (tempo real). Comunica-se exclusivamente via HTTP com a API FastAPI (`docs/contrato-api-t3.md`) ou com o provedor simulado local (`MockItineraryApiService`).

## Requisitos e Permissões

- **SDK:** Dart `>=3.4.0 <4.0.0`, Flutter `stable` (testado em 3.50.1), Android SDK 35/36.
- **AndroidManifest:** `INTERNET`, `ACCESS_FINE_LOCATION`, `ACCESS_COARSE_LOCATION`, `RECORD_AUDIO`, `usesCleartextTraffic="true"` e `<queries>` para `RecognitionService`, `https`, `geo` e `waze`.

## Dependências

| Pacote | Uso |
|---|---|
| `http` | `GET /health`, `POST /itineraries`, `POST /itineraries/stops/replace` |
| `speech_to_text` | Transcrição local de voz (`pt_BR`) |
| `flutter_map` + `latlong2` | Renderização OpenStreetMap, marcadores, rota e seleção manual |
| `geolocator` | GPS do dispositivo + fallback Porto Alegre |
| `url_launcher` | Deep links externos para Google Maps e Waze |
| `shared_preferences` | Persistência local de `feedback_aprovados`, `feedback_rejeitados`, `API_BASE_URL` e modo Mock |

## Variáveis de Compilação (`--dart-define`)

- `API_BASE_URL` (padrão: `http://127.0.0.1:8000`) — URL do FastAPI.
- `USE_MOCK_API` (padrão: `false`) — ativa `MockItineraryApiService` offline.

## Estrutura de Pastas

```text
mobile/
  android/  ios/  web/         configurações de plataforma (Android, iOS e Web)
  lib/
    main.dart                  ponto de entrada e MaterialApp
    config.dart                defaults de API, fallback de coordenadas e limites de caminhada
    theme/app_theme.dart       tema Material 3, paleta e estilos por categoria
    models/
      place.dart               Place, LocationPoint, ScheduleInfo, AccessibilityInfo
      itinerary.dart           ItineraryRequest/Response, ItineraryStop, ReplaceStopRequest/Response, WeatherInfo, TransportMode
    services/
      api_service.dart         ItineraryApiService + HttpItineraryApiService
      mock_api_service.dart    implementação offline compatível com o contrato HTTP
      location_service.dart    GPS + fallback + cálculo Haversine
      voice_service.dart       wrapper de SpeechToText (pt_BR)
      navigation_service.dart  abertura externa Google Maps / Waze / URL
      feedback_service.dart    leitura/escrita em SharedPreferences
    screens/
      home_screen.dart         fluxo voz -> digitação -> wizard deslizável (PageView)
      history_screen.dart      histórico local de roteiros passados com avaliação rápida
      manual_location_screen.dart  seleção manual de ponto de partida por toque no mapa
      itinerary_screen.dart    progresso automático por GPS, abas Mapa | Resumo, troca e feedback
      map_screen.dart          tela dedicada envolvendo ItineraryMapView
    widgets/
      pulsing_mic_button.dart  botão circular de voz com animação pulsante
      user_menu_overlay.dart   painel lateral do usuário (direita->esquerda) e aviso de cancelamento (baixo->cima)
      top_notification.dart    notificações flutuantes no topo via Overlay
      itinerary_map_view.dart  mapa OpenStreetMap com polyline, pinos e card inferior
      summary_banner.dart      resumo de clima, custo honesto, tempo e distância
      stop_card.dart           timeline de paradas com ações e feedback
      stop_details_sheet.dart  bottom sheet de horários, descrição, tags e link oficial
      accessibility_badge.dart selos de acessibilidade e rampa
  test/
    models_test.dart           serialização do contrato e Haversine
    mock_api_service_test.dart geração, filtros e troca stateless
    widget_test.dart           fluxos de UI (home, menu, wizard, mapa, resumo, troca, alerta)
```

## Comandos

```bash
# Android físico via USB (backend na porta 8000)
adb reverse tcp:8000 tcp:8000
flutter pub get
flutter run --dart-define=API_BASE_URL=http://127.0.0.1:8000

# Emulador Android / Modo Mock
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000
flutter run --dart-define=USE_MOCK_API=true

# Qualidade e build
flutter analyze --no-fatal-infos
flutter test
flutter build apk --release
flutter build web --release --base-href "/Desafio_Final_GC26/"
```

## Deploy Automático (GitHub Actions)

O workflow `.github/workflows/deploy-mobile.yml` dispara automaticamente em `push` na `main` (quando `mobile/**` muda) ou manualmente via `workflow_dispatch`:

- **Flutter Web (GitHub Pages):** publica a versão web em `https://<owner>.github.io/<repo>/` (ideal para acesso via QR Code em qualquer dispositivo).
- **APK Android (GitHub Releases):** gera e atualiza o arquivo `itinerarios-personalizados-android.apk` na release fixa `latest-apk`.

### Configuração única no repositório GitHub

1. **GitHub Pages:** em *Settings → Pages → Build and deployment → Source*, selecione **GitHub Actions**.
2. **URL do Backend:** quando o FastAPI estiver publicado (ex.: Render), crie a variável `API_BASE_URL` em *Settings → Secrets and variables → Actions → Variables*. Enquanto estiver vazia, o build publicado inicia automaticamente em modo simulado (`USE_MOCK_API=true`).
