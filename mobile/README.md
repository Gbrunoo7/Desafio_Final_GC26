# T4 — Mobile (Flutter)

Aplicativo do Fluxo 2 (tempo real). Fala **apenas** com o backend FastAPI; nunca acessa o
Supabase nem as APIs de dados diretamente.

## Primeira configuração

As pastas de plataforma (android/, ios/…) não estão versionadas ainda. Para gerá-las e
instalar as dependências do MVP:

```bash
cd mobile
flutter create . --project-name itinerarios_personalizados --platforms android,ios
flutter pub add http speech_to_text flutter_map latlong2 geolocator url_launcher shared_preferences
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000
```

`10.0.2.2` é o `localhost` da máquina visto pelo emulador Android.

## Estrutura

```text
lib/
  main.dart      inicialização do app
  config.dart    URL do backend
  models/        Place, ItineraryStop, Itinerary (espelham docs/contrato-api-t3.md)
  services/      cliente HTTP do backend, GPS, voz, feedback local
  screens/       conversa (voz/texto/seleção), itinerário, mapa
  widgets/       cartão de parada, selos de acessibilidade, tags
test/
```

## Funcionalidades e pacotes

| Funcionalidade | Pacote |
|---|---|
| Voz transcrita no aparelho, com opção de texto ou seleção rápida | `speech_to_text` |
| Itinerário com custo/tempo totais, selos e tags | — |
| Mapa com posição do usuário e pinos das paradas | `flutter_map`, `latlong2` |
| GPS e distância até cada parada | `geolocator` |
| Abrir parada no Google Maps ou no Waze | `url_launcher` |
| Troca de uma parada (`POST /itineraries/stops/replace`) | `http` |
| Feedback "Gostei / Não gostei" local; rejeitados vão em `feedback_rejeitados` | `shared_preferences` |

Contrato HTTP: [docs/contrato-api-t3.md](../docs/contrato-api-t3.md).
